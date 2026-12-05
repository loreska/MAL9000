param([switch]$SelfTest, [switch]$Demo, [string]$RenderPreview, [ValidateSet("it","en")][string]$Language="it")

$ErrorActionPreference = 'Stop'

$script:Translations = @{}
if ($Language -eq 'en') {
    $script:Translations = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'lang\en.psd1')
}
function Get-Text([string]$Text) {
    if ($script:Translations.ContainsKey($Text)) { return $script:Translations[$Text] }
    return $Text
}

Add-Type -AssemblyName System.Net.Http
if (-not ('MAL9000Discovery.Scanner' -as [type])) {
    if ($PSVersionTable.PSVersion.Major -ge 6) {
        Add-Type -Path (Join-Path $PSScriptRoot 'SearchCore.cs')
    } else {
        Add-Type -Path (Join-Path $PSScriptRoot 'SearchCore.cs') -ReferencedAssemblies System.dll,System.Core.dll,System.Net.Http.dll
    }
}

function ConvertTo-IPv4Number([string]$Address) {
    $bytes = [System.Net.IPAddress]::Parse($Address).GetAddressBytes()
    if ($bytes.Length -ne 4) { throw 'Serve un indirizzo IPv4.' }
    return [uint64]$bytes[0] * 16777216 + [uint64]$bytes[1] * 65536 + [uint64]$bytes[2] * 256 + [uint64]$bytes[3]
}

function ConvertFrom-IPv4Number([uint64]$Number) {
    return '{0}.{1}.{2}.{3}' -f (($Number -shr 24) -band 255), (($Number -shr 16) -band 255), (($Number -shr 8) -band 255), ($Number -band 255)
}

function Test-PrivateIPv4([string]$Address) {
    if ($Address -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return $false }
    $parsed = $null
    if (-not [System.Net.IPAddress]::TryParse($Address, [ref]$parsed)) { return $false }
    $b = $parsed.GetAddressBytes()
    return $b.Length -eq 4 -and ($b[0] -eq 10 -or ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or ($b[0] -eq 192 -and $b[1] -eq 168))
}

function Get-SearchRange([string]$Address, [string]$Mask) {
    if (-not (Test-PrivateIPv4 $Address)) { throw 'Scegli una rete IPv4 privata.' }
    $ip = ConvertTo-IPv4Number $Address
    $maskNumber = ConvertTo-IPv4Number $Mask
    $inverse = 4294967295 - $maskNumber
    if (($inverse -band ($inverse + 1)) -ne 0) { throw 'Maschera di rete non valida.' }
    $limited = $maskNumber -lt 4294967040
    if ($limited) { $maskNumber = [uint64]4294967040 }
    $network = $ip -band $maskNumber
    $broadcast = $network + (4294967295 - $maskNumber)
    $first = $network + 1
    $last = $broadcast - 1
    if ($broadcast - $network -le 1) { $first = $network; $last = $broadcast }
    $addresses = [System.Collections.Generic.List[string]]::new()
    for ($value = $first; $value -le $last; $value++) {
        if ($value -ne $ip) { $addresses.Add((ConvertFrom-IPv4Number $value)) }
    }
    return [pscustomobject]@{
        Addresses = $addresses.ToArray()
        Description = (ConvertFrom-IPv4Number $first) + ' - ' + (ConvertFrom-IPv4Number $last)
        Limited = $limited
    }
}

function Read-MalState([string]$Json) {
    try {
        $state = ConvertFrom-Json -InputObject $Json
        if ($null -eq $state) { return $null }
        $names = @($state.PSObject.Properties.Name)
        foreach ($key in @('fondo','sessione','minuti','archivio','sensore','durataPlateau','etaRaddoppio','temperatura')) {
            if ($names -notcontains $key) { return $null }
        }
        if ($state.sessione -isnot [bool] -or $state.archivio -isnot [bool] -or $state.sensore -isnot [bool]) { return $null }
        if ($state.fondo -is [string] -or $null -eq $state.fondo) { return $null }
        $height = [double]$state.fondo
        if ([double]::IsNaN($height) -or [double]::IsInfinity($height) -or $height -lt 0 -or $height -gt 1500) { return $null }
        return $state
    } catch { return $null }
}

function Get-LocalNetworks {
    $items = @()
    foreach ($adapter in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($adapter.OperationalStatus -ne 'Up' -or $adapter.NetworkInterfaceType -notin @('Ethernet','Wireless80211')) { continue }
        $properties = $adapter.GetIPProperties()
        if (-not @($properties.GatewayAddresses | Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' -and $_.Address.ToString() -ne '0.0.0.0' }).Count) { continue }
        foreach ($unicast in $properties.UnicastAddresses) {
            $address = $unicast.Address.ToString()
            if (-not (Test-PrivateIPv4 $address)) { continue }
            $mask = $unicast.IPv4Mask.ToString()
            $items += [pscustomobject]@{
                Address = $address
                Mask = $mask
                Wifi = $adapter.NetworkInterfaceType -eq 'Wireless80211'
                Name = $adapter.Name
                Label = $adapter.Name + '   ' + $address
            }
        }
    }
    return @($items | Sort-Object @{Expression='Wifi';Descending=$true},Name)
}

if ($SelfTest) {
    foreach ($value in @('192.168.1.1','10.2.3.4','172.16.0.1','172.31.255.254')) {
        if (-not (Test-PrivateIPv4 $value)) { throw 'Indirizzo privato non riconosciuto.' }
    }
    foreach ($value in @('8.8.8.8','172.32.0.1','127.0.0.1','192.168.1','192.168.1.300')) {
        if (Test-PrivateIPv4 $value) { throw 'Indirizzo non locale accettato.' }
    }
    $range = Get-SearchRange '192.168.4.20' '255.255.255.0'
    if ($range.Addresses.Count -ne 253 -or $range.Addresses -contains '192.168.4.20' -or $range.Limited) { throw 'Intervallo /24 errato.' }
    $range = Get-SearchRange '10.23.7.20' '255.0.0.0'
    if (-not $range.Limited -or $range.Addresses.Count -ne 253 -or $range.Addresses[0] -ne '10.23.7.1') { throw 'Limite di ricerca errato.' }
    $range = Get-SearchRange '192.168.1.130' '255.255.255.128'
    if ($range.Addresses.Count -ne 125 -or $range.Addresses[0] -ne '192.168.1.129') { throw 'Intervallo /25 errato.' }
    $valid = '{"fondo":150,"sessione":true,"minuti":20,"archivio":true,"sensore":true,"durataPlateau":0,"etaRaddoppio":null,"temperatura":20.5}'
    if ($null -eq (Read-MalState $valid) -or $null -ne (Read-MalState '{"status":"ok"}') -or $null -ne (Read-MalState 'HTML')) { throw 'Riconoscimento dispositivo errato.' }
    $empty = [MAL9000Discovery.Scanner]::new(2,1000)
    $empty.Start([string[]]@())
    if (-not $empty.IsComplete -or $empty.Total -ne 0) { throw 'Ricerca vuota errata.' }
    $empty.Dispose()
    Write-Output 'PASS: compilazione helper, indirizzi privati, intervalli /24 e /25, limite reti grandi, riconoscimento JSON, chiusura scanner. Nessuna ricerca di rete eseguita.'
    return
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$form = [System.Windows.Forms.Form]::new()
$form.Text = (Get-Text 'MAL 9000 - Trova il monitor')
$form.ClientSize = [System.Drawing.Size]::new(850,510)
$form.MinimumSize = $form.Size
$form.MaximizeBox = $false
$form.StartPosition = 'CenterScreen'
$form.BackColor = [System.Drawing.Color]::FromArgb(22,22,22)
$form.ForeColor = [System.Drawing.Color]::FromArgb(241,235,224)
$form.Font = [System.Drawing.Font]::new('Segoe UI',10)
$iconPath = Join-Path $PSScriptRoot 'assets\MAL9000.ico'
if (Test-Path -LiteralPath $iconPath) { $form.Icon = [System.Drawing.Icon]::new($iconPath) }
$eye = [System.Windows.Forms.PictureBox]::new()
$eye.SetBounds(24,118,180,180)
$eye.SizeMode = 'Zoom'
$reference = [System.Drawing.Image]::FromFile((Join-Path $PSScriptRoot 'assets\MAL9000.jpg'))
$eyeBitmap = [System.Drawing.Bitmap]::new(260,260)
$graphics = [System.Drawing.Graphics]::FromImage($eyeBitmap)
$graphics.DrawImage($reference,[System.Drawing.Rectangle]::new(0,0,260,260),[System.Drawing.Rectangle]::new(252,134,260,260),[System.Drawing.GraphicsUnit]::Pixel)
$graphics.Dispose()
$reference.Dispose()
$eye.Image = $eyeBitmap
$circle = [System.Drawing.Drawing2D.GraphicsPath]::new()
$circle.AddEllipse(0,0,180,180)
$eye.Region = [System.Drawing.Region]::new($circle)
$circle.Dispose()
$form.Controls.Add($eye)
$side = [System.Windows.Forms.Panel]::new()
$side.SetBounds(225,0,1,510)
$side.BackColor = [System.Drawing.Color]::FromArgb(130,123,114)
$form.Controls.Add($side)

function Add-Label([string]$Text,[int]$X,[int]$Y,[int]$Width,[int]$Height) {
    $label = [System.Windows.Forms.Label]::new()
    $label.Text = $Text
    $label.SetBounds($X,$Y,$Width,$Height)
    $form.Controls.Add($label)
    return $label
}
function Add-Button([string]$Text,[int]$X,[int]$Y,[int]$Width) {
    $button = [System.Windows.Forms.Button]::new()
    $button.Text = $Text
    $button.SetBounds($X,$Y,$Width,35)
    $button.FlatStyle = 'Flat'
    $button.BackColor = [System.Drawing.Color]::FromArgb(53,45,41)
    $form.Controls.Add($button)
    return $button
}
$title = Add-Label 'MAL 9000' 20 34 200 44
$title.Font = [System.Drawing.Font]::new('Segoe UI',23,[System.Drawing.FontStyle]::Bold)
$subtitle = Add-Label (Get-Text 'MISURA ALTEZZA LIEVITO') 26 86 190 24
if ($Language -eq 'en') { $subtitle.Font = [System.Drawing.Font]::new('Segoe UI',8.5) }
$quote = Add-Label (Get-Text 'Buongiorno, Dave. Troviamo il vasetto.') 26 323 180 110
$quote.Font = [System.Drawing.Font]::new('Segoe UI',11,[System.Drawing.FontStyle]::Italic)
$quote.ForeColor = [System.Drawing.Color]::FromArgb(238,193,154)
$null = Add-Label (Get-Text 'SISTEMA DI RICERCA LOCALE') 26 472 195 24
$heading = Add-Label (Get-Text 'TROVA IL TUO MONITOR') 249 31 570 30
$heading.Font = [System.Drawing.Font]::new('Segoe UI',15,[System.Drawing.FontStyle]::Bold)
$null = Add-Label (Get-Text 'Rete del computer') 250 87 550 24
$network = [System.Windows.Forms.ComboBox]::new()
$network.SetBounds(250,115,565,29)
$network.DropDownStyle = 'DropDownList'
$network.FlatStyle = 'Flat'
$network.DisplayMember = 'Label'
$network.BackColor = [System.Drawing.Color]::FromArgb(35,35,35)
$network.ForeColor = $form.ForeColor
$network.DrawMode = 'OwnerDrawFixed'
$network.ItemHeight = 24
$network.Add_DrawItem({
    param($sender,$eventArgs)
    $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(35,35,35))
    $eventArgs.Graphics.FillRectangle($brush,$eventArgs.Bounds)
    $brush.Dispose()
    if ($eventArgs.Index -ge 0) {
        [System.Windows.Forms.TextRenderer]::DrawText($eventArgs.Graphics,[string]$sender.Items[$eventArgs.Index].Label,$form.Font,$eventArgs.Bounds,$form.ForeColor,[System.Windows.Forms.TextFormatFlags]::Left)
    }
})
$form.Controls.Add($network)
$search = Add-Button (Get-Text 'CERCA SULLA RETE') 250 164 190
$search.BackColor = [System.Drawing.Color]::FromArgb(139,25,20)
$cancel = Add-Button (Get-Text 'INTERROMPI') 452 164 145
$cancel.Enabled = $false
$status = Add-Label (Get-Text 'Scegli la rete a cui e'' collegato il monitor.') 250 219 565 52
$progress = [System.Windows.Forms.Panel]::new()
$progress.SetBounds(250,279,565,7)
$progress.BackColor = [System.Drawing.Color]::FromArgb(65,59,54)
$progressFill = [System.Windows.Forms.Panel]::new()
$progressFill.SetBounds(0,0,0,7)
$progressFill.BackColor = [System.Drawing.Color]::FromArgb(235,55,33)
$progress.Controls.Add($progressFill)
$form.Controls.Add($progress)
$found = [System.Windows.Forms.ListBox]::new()
$found.SetBounds(250,305,565,80)
$found.BackColor = [System.Drawing.Color]::FromArgb(32,32,32)
$found.ForeColor = $form.ForeColor
$found.DisplayMember = 'Label'
$found.DrawMode = 'OwnerDrawFixed'
$found.ItemHeight = 26
$found.Add_DrawItem({
    param($sender,$eventArgs)
    if ($eventArgs.Index -lt 0) { return }
    $background = [System.Drawing.Color]::FromArgb(32,32,32)
    if (($eventArgs.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0) { $background = [System.Drawing.Color]::FromArgb(105,26,21) }
    $brush = [System.Drawing.SolidBrush]::new($background)
    $eventArgs.Graphics.FillRectangle($brush,$eventArgs.Bounds)
    $brush.Dispose()
    [System.Windows.Forms.TextRenderer]::DrawText($eventArgs.Graphics,[string]$sender.Items[$eventArgs.Index].Label,$form.Font,$eventArgs.Bounds,$form.ForeColor,[System.Windows.Forms.TextFormatFlags]::Left)
})
$form.Controls.Add($found)
$open = Add-Button (Get-Text 'APRI DASHBOARD') 250 403 190
$open.Enabled = $false
$copy = Add-Button (Get-Text 'COPIA INDIRIZZO') 452 403 185
$copy.Enabled = $false
$null = Add-Label (Get-Text 'Ricerca IPv4 sulla rete privata. Nessuna credenziale richiesta.') 250 472 565 24
$script:scanner = $null
$script:cancelled = $false
$script:seen = @{}
$timer = [System.Windows.Forms.Timer]::new()
$timer.Interval = 150

function Start-Discovery {
    if ($null -eq $network.SelectedItem) { return }
    if ($Demo) {
        $found.Items.Clear()
        [void]$found.Items.Add([pscustomobject]@{Address='192.168.1.42';Label='192.168.1.42   -   MAL 9000 / 5.8.1 (demo)'})
        $found.SelectedIndex=0
        $open.Enabled=$copy.Enabled=$true
        $quote.Text=(Get-Text 'Affermativo, Dave. Ho trovato il vasetto.')
        $status.Text=(Get-Text 'ANTEPRIMA - Risultato simulato, nessuna ricerca di rete eseguita.')
        $progressFill.Width=$progress.Width
        return
    }
    if ($null -ne $script:scanner) { $script:scanner.Dispose() }
    $range = Get-SearchRange $network.SelectedItem.Address $network.SelectedItem.Mask
    $script:seen = @{}
    $script:cancelled = $false
    $found.Items.Clear()
    $open.Enabled = $copy.Enabled = $false
    $progressFill.Width = 0
    $quote.Text = (Get-Text 'Mi dispiace, Dave. Devo prima trovare il vasetto.')
    $status.Text = (Get-Text 'Ricerca ') + $range.Description + (Get-Text '. Attendi circa 10-20 secondi.')
    if ($range.Limited) { $status.Text += (Get-Text ' Rete ampia: controllo la porzione /24 vicina al computer.') }
    $search.Enabled = $network.Enabled = $false
    $cancel.Enabled = $true
    $script:scanner = [MAL9000Discovery.Scanner]::new(24,1300)
    $script:scanner.Start([string[]]$range.Addresses)
    $timer.Start()
}

$search.Add_Click({
    try { Start-Discovery } catch {
        $timer.Stop()
        if ($null -ne $script:scanner) { $script:scanner.Dispose(); $script:scanner=$null }
        $status.Text = (Get-Text 'Ricerca non avviata. Controlla la rete del computer.')
        $search.Enabled = $network.Enabled = $true
        $cancel.Enabled = $false
    }
})
$cancel.Add_Click({ if ($null -ne $script:scanner) { $script:cancelled=$true; $script:scanner.Cancel(); $status.Text=(Get-Text 'Interruzione in corso...') } })
$timer.Add_Tick({
    if ($null -eq $script:scanner) { $timer.Stop(); return }
    $item = $script:scanner.Read()
    while ($null -ne $item) {
        $state = Read-MalState $item.Json
        if ($null -ne $state -and -not $script:seen.ContainsKey($item.Address)) {
            $script:seen[$item.Address] = $true
            $version = 'Monitor Lievito Madre'
            if ($null -ne $state.PSObject.Properties['versione']) { $version = 'MAL 9000 / ' + [string]$state.versione }
            [void]$found.Items.Add([pscustomobject]@{Address=$item.Address;Label=($item.Address+'   -   '+$version)})
            $found.SelectedIndex = 0
            $open.Enabled = $copy.Enabled = $true
        }
        $item = $script:scanner.Read()
    }
    $progressFill.Width = [int]($progress.Width * $script:scanner.Completed / [Math]::Max(1,$script:scanner.Total))
    if ($script:scanner.IsComplete) {
        $timer.Stop()
        $search.Enabled = $network.Enabled = $true
        $cancel.Enabled = $false
        if ($script:cancelled) { $status.Text=(Get-Text 'Ricerca interrotta. Risultati trovati: ')+$found.Items.Count }
        elseif ($found.Items.Count) { $status.Text=(Get-Text 'Dispositivo trovato. Selezionalo e premi Apri dashboard.'); $quote.Text=(Get-Text 'Affermativo, Dave. Ho trovato il vasetto.') }
        else { $status.Text=(Get-Text 'Nessun MAL trovato. Verifica stessa rete Wi-Fi, scheda accesa e riprova.') }
        $script:scanner.Dispose()
        $script:scanner = $null
    }
})
$open.Add_Click({
    if ($Demo) { [void][System.Windows.Forms.MessageBox]::Show((Get-Text 'Anteprima locale. Nessuna dashboard reale da aprire.'),'MAL 9000'); return }
    if ($null -ne $found.SelectedItem) {
        try { Start-Process ('http://' + $found.SelectedItem.Address + '/') } catch { $status.Text=(Get-Text 'Browser non avviato. Copia l''indirizzo e aprilo manualmente.') }
    }
})
$copy.Add_Click({ if ($null -ne $found.SelectedItem) { [System.Windows.Forms.Clipboard]::SetText('http://' + $found.SelectedItem.Address + '/') } })
$form.Add_Shown({
    if ($Demo) { return }
    try {
        foreach ($item in (Get-LocalNetworks)) { [void]$network.Items.Add($item) }
        if ($network.Items.Count) { $network.SelectedIndex=0 } else {
            $status.Text=(Get-Text 'Nessuna rete IPv4 privata disponibile. Collega il PC al Wi-Fi del monitor e riapri.')
            $search.Enabled=$false
        }
    } catch { $status.Text=(Get-Text 'Elenco delle reti non disponibile. Controlla la connessione del PC.'); $search.Enabled=$false }
})
$form.Add_FormClosed({
    $timer.Stop()
    if ($null -ne $script:scanner) { $script:scanner.Dispose() }
    $timer.Dispose()
})
if ($Demo -or $RenderPreview) {
    $Demo = $true
    [void]$network.Items.Add([pscustomobject]@{Address='192.168.1.100';Mask='255.255.255.0';Label='Wi-Fi   192.168.1.100 (demo)'})
    $network.SelectedIndex=0
    Start-Discovery
}
if ($RenderPreview) {
    $form.CreateControl()
    foreach ($control in $form.Controls) { $control.CreateControl() }
    $bitmap = [System.Drawing.Bitmap]::new($form.Width,$form.Height)
    $form.DrawToBitmap($bitmap,[System.Drawing.Rectangle]::new(0,0,$form.Width,$form.Height))
    $compositor = [System.Drawing.Graphics]::FromImage($bitmap)
    $origin = $form.PointToScreen([System.Drawing.Point]::Empty)
    $offsetX = $origin.X - $form.Left
    $offsetY = $origin.Y - $form.Top
    foreach ($control in $form.Controls) {
        $tile = [System.Drawing.Bitmap]::new([Math]::Max(1,$control.Width),[Math]::Max(1,$control.Height))
        $control.DrawToBitmap($tile,[System.Drawing.Rectangle]::new(0,0,$control.Width,$control.Height))
        if ($control -eq $progress -and $progressFill.Width -gt 0) {
            $tileGraphics = [System.Drawing.Graphics]::FromImage($tile)
            $brush = [System.Drawing.SolidBrush]::new($progressFill.BackColor)
            $tileGraphics.FillRectangle($brush,0,0,$progressFill.Width,$progressFill.Height)
            $brush.Dispose()
            $tileGraphics.Dispose()
        }
        if ($control -eq $network) {
            $tileGraphics = [System.Drawing.Graphics]::FromImage($tile)
            $tileGraphics.Clear($network.BackColor)
            if ($null -ne $network.SelectedItem) {
                [System.Windows.Forms.TextRenderer]::DrawText($tileGraphics,[string]$network.SelectedItem.Label,$form.Font,[System.Drawing.Point]::new(5,3),$form.ForeColor)
            }
            $tileGraphics.Dispose()
        }
        $savedState = $compositor.Save()
        if ($null -ne $control.Region) {
            $clip = $control.Region.Clone()
            $clip.Translate($control.Left+$offsetX,$control.Top+$offsetY)
            $compositor.SetClip($clip,[System.Drawing.Drawing2D.CombineMode]::Replace)
            $clip.Dispose()
        }
        $compositor.DrawImageUnscaled($tile,$control.Left+$offsetX,$control.Top+$offsetY)
        $compositor.Restore($savedState)
        $tile.Dispose()
    }
    $compositor.Dispose()
    $bitmap.Save($RenderPreview,[System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
    $timer.Dispose()
    $eyeBitmap.Dispose()
    $form.Dispose()
    return
}
[void]$form.ShowDialog()
$eyeBitmap.Dispose()
$form.Dispose()
