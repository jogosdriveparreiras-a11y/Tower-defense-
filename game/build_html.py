from pathlib import Path
template=Path('game/template.html').read_text()
engine=Path('game/engine.py').read_text()
html=template.replace('__ENGINE__','\n'+engine)
Path('index.html').write_text(html);Path('frost.html').write_text(html)
