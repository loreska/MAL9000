"""Read private-chat IDs for a dedicated Telegram bot without printing its token."""
import argparse
import getpass
import json
import re
import urllib.error
import urllib.request

MESSAGES={
    'en':{
        'prompt':'Bot token (hidden input): ', 'invalid':'Unrecognized token format.',
        'http':'Telegram request failed. HTTP status',
        'check':'Check the token and that the dedicated bot has no webhook.',
        'network':'Response unavailable. Check your network and bot configuration.',
        'not_ok':'Telegram did not confirm the request.',
        'empty':'No private chat found. Send /start to your bot and try again.',
        'multiple':'Several chats found. Identify yours using a dedicated bot.'
    },
    'it':{
        'prompt':'Token del bot (input nascosto): ', 'invalid':'Formato del token non riconosciuto.',
        'http':'Richiesta Telegram fallita. Codice HTTP',
        'check':'Controlla token e assenza di un webhook sul bot dedicato.',
        'network':'Risposta non disponibile. Controlla rete e configurazione del bot.',
        'not_ok':'Telegram non ha confermato la richiesta.',
        'empty':'Nessuna chat privata trovata. Invia /start al tuo bot e riprova.',
        'multiple':'Più chat trovate. Identifica la tua usando un bot dedicato.'
    }
}

def main(language='en'):
    text=MESSAGES[language]
    token=getpass.getpass(text['prompt']).strip()
    if not re.fullmatch(r'\d+:[A-Za-z0-9_-]+',token):
        print(text['invalid']);return 1
    try:
        with urllib.request.urlopen('https://api.telegram.org/bot'+token+'/getUpdates',timeout=15) as response:
            data=json.load(response)
    except urllib.error.HTTPError as error:
        print(text['http'],error.code);print(text['check']);return 1
    except (urllib.error.URLError,TimeoutError,ValueError):
        print(text['network']);return 1
    if not isinstance(data,dict) or not data.get('ok'):
        print(text['not_ok']);return 1
    ids=set()
    for update in data.get('result',[]):
        chat=update.get('message',{}).get('chat',{})
        if chat.get('type')=='private' and isinstance(chat.get('id'),int):
            ids.add(chat['id'])
    if not ids:
        print(text['empty']);return 1
    for chat_id in sorted(ids):
        print('CHAT_ID =',chat_id)
    if len(ids)>1: print(text['multiple'])
    return 0

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--language',choices=('it','en'),default='en')
    raise SystemExit(main(parser.parse_args().language))
