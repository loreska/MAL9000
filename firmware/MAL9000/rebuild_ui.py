"""Aggiorna la pagina gzip nel .ino a partire da interfaccia.html."""
from pathlib import Path
import gzip
import re

root = Path(__file__).resolve().parent
html_path = root / 'interfaccia.html'
sketch_path = root / 'MAL9000.ino'
compressed = gzip.compress(html_path.read_bytes(), compresslevel=9, mtime=0)
lines = []
for offset in range(0, len(compressed), 20):
    lines.append('  ' + ','.join(f'0x{value:02x}' for value in compressed[offset:offset+20]) + ',')
replacement = 'const uint8_t PAGE_GZIP[] PROGMEM = {\n' + '\n'.join(lines) + '\n};'
source = sketch_path.read_text(encoding='utf-8')
pattern = r'const uint8_t PAGE_GZIP\[\] PROGMEM = \{[\s\S]*?\n\};'
updated, count = re.subn(pattern, lambda _: replacement, source)
if count != 1:
    raise SystemExit('Blocco PAGE_GZIP non riconosciuto. Sketch lasciato invariato.')
sketch_path.write_text(updated, encoding='utf-8')
print('Interfaccia aggiornata. Dimensione della pagina gzip:', len(compressed), 'byte.')
print('Esegui Verifica in Arduino IDE prima del caricamento.')
