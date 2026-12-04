"""Checks store listing fields in docs/store/listing.md against store limits."""
import re, sys
text = open(sys.argv[1] if len(sys.argv) > 1 else 'docs/store/listing.md', encoding='utf-8').read()
limits = {'Tên app': 30, 'Mô tả ngắn': 80, 'Phụ đề': 30, 'Từ khoá': 100, 'Promotional text': 170}
bad = 0
for row in re.findall(r'^\| (.+?) \| `(.+?)` \|$', text, re.M):
    for key, lim in limits.items():
        if key in row[0]:
            n = len(row[1])
            ok = n <= lim
            bad += not ok
            print(f"{'ok ' if ok else 'TOO LONG'} {n:4}/{lim}  {key}")
desc = re.search(r'## Mô tả đầy đủ.*?```\n(.*?)```', text, re.S).group(1)
print(f"{'ok ' if len(desc) <= 4000 else 'TOO LONG'} {len(desc):4}/4000  Mô tả đầy đủ")
sys.exit(1 if bad or len(desc) > 4000 else 0)
