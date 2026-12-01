import re, sys

for f in sys.argv[1:]:
    s = open(f).read()
    els = re.findall(r"<(?:path|circle|ellipse|polygon)\b[^>]*?/>", s)
    print("=====", f, len(els))
    for i, e in enumerate(els):
        fill = re.search(r'fill="([^"]+)"', e)
        print(i, fill.group(1) if fill else "-", e[:130].replace("\n", " "))
