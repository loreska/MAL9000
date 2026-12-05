using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Net;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

namespace MAL9000Discovery
{
    public sealed class ProbeResult
    {
        public string Address;
        public string Json;
    }

    public sealed class Scanner : IDisposable
    {
        private readonly HttpClient client;
        private readonly SemaphoreSlim slots;
        private readonly CancellationTokenSource cancellation = new CancellationTokenSource();
        private readonly ConcurrentQueue<ProbeResult> results = new ConcurrentQueue<ProbeResult>();
        private Task all = Task.FromResult(0);
        private int completed;
        private int disposed;
        private int total;
        private bool started;

        public Scanner(int concurrency, int timeoutMilliseconds)
        {
            slots = new SemaphoreSlim(concurrency, concurrency);
            var handler = new HttpClientHandler();
            handler.UseProxy = false;
            handler.UseCookies = false;
            handler.AllowAutoRedirect = false;
            handler.AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate;
            client = new HttpClient(handler);
            client.Timeout = TimeSpan.FromMilliseconds(timeoutMilliseconds);
            client.MaxResponseContentBufferSize = 32768;
            client.DefaultRequestHeaders.Accept.ParseAdd("application/json");
            client.DefaultRequestHeaders.UserAgent.ParseAdd("MAL9000-Discovery/1.0");
        }

        public int Completed { get { return Interlocked.CompareExchange(ref completed, 0, 0); } }
        public int Total { get { return total; } }
        public bool IsComplete { get { return all.IsCompleted; } }

        public void Start(string[] addresses)
        {
            if (started) throw new InvalidOperationException("Avvia una nuova istanza per ripetere la ricerca.");
            started = true;
            total = addresses.Length;
            var tasks = new List<Task>();
            foreach (string address in addresses) tasks.Add(Probe(address));
            all = Task.WhenAll(tasks.ToArray());
        }

        private async Task Probe(string address)
        {
            bool acquired = false;
            try
            {
                await slots.WaitAsync(cancellation.Token).ConfigureAwait(false);
                acquired = true;
                string url = "http://" + address + "/stato?breve=1";
                using (HttpResponseMessage response = await client.GetAsync(url, cancellation.Token).ConfigureAwait(false))
                {
                    if (!response.IsSuccessStatusCode || response.Content.Headers.ContentType == null) return;
                    if (!string.Equals(response.Content.Headers.ContentType.MediaType, "application/json", StringComparison.OrdinalIgnoreCase)) return;
                    string json = await response.Content.ReadAsStringAsync().ConfigureAwait(false);
                    if (json.Length <= 32768) results.Enqueue(new ProbeResult { Address = address, Json = json });
                }
            }
            catch (Exception)
            {
                // Dispositivi assenti, timeout e risposte incompatibili non sono risultati.
            }
            finally
            {
                if (acquired) slots.Release();
                Interlocked.Increment(ref completed);
            }
        }

        public ProbeResult Read()
        {
            ProbeResult result;
            return results.TryDequeue(out result) ? result : null;
        }

        public void Cancel() { cancellation.Cancel(); }

        public void Dispose()
        {
            if (Interlocked.Exchange(ref disposed, 1) != 0) return;
            cancellation.Cancel();
            client.Dispose();
            all.ContinueWith(delegate(Task ignored)
            {
                slots.Dispose();
                cancellation.Dispose();
            }, TaskScheduler.Default);
        }
    }
}
