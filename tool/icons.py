from pathlib import Path
import struct,subprocess
def icon(size):
 return subprocess.check_output(['rsvg-convert','-w',str(size),'tool/mark.svg'])
for folder in ['macos/Runner/Assets.xcassets/AppIcon.appiconset','ios/Runner/Assets.xcassets/AppIcon.appiconset','android/app/src/main/res']:
 for f in Path(folder).rglob('*.png'):
  if folder.startswith('android') and f.name!='ic_launcher.png':continue
  f.write_bytes(icon(struct.unpack('>I',f.read_bytes()[16:20])[0]))
sizes=[16,24,32,48,64,128,256]
offset=6+len(sizes)*16
payload=bytearray()
header=bytearray(struct.pack('<HHH',0,1,len(sizes)))
for n in sizes:
 b=icon(n)
 header+=struct.pack('<BBBBHHII',n%256,n%256,0,0,1,32,len(b),offset+len(payload))
 payload+=b
Path('windows/runner/resources/app_icon.ico').write_bytes(header+payload)
