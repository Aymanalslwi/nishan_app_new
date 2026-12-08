from html.parser import HTMLParser

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

class TagChecker(HTMLParser):
    def __init__(self):
        super().__init__()
        self.stack = []
        self.void_elements = {
            'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input',
            'link', 'meta', 'param', 'source', 'track', 'wbr'
        }
        self.svg_elements = {'path', 'polygon', 'circle', 'line', 'defs', 'linearGradient', 'stop', 'text', 'svg'}
        self.errors = []

    def handle_starttag(self, tag, attrs):
        if tag.lower() not in self.void_elements:
            self.stack.append((tag.lower(), self.getpos()))

    def handle_endtag(self, tag):
        tag = tag.lower()
        if tag in self.void_elements:
            return
        if not self.stack:
            self.errors.append(f"Unexpected end tag </{tag}> at line {self.getpos()[0]}")
            return
        
        # Look back for matching tag
        for i in range(len(self.stack) - 1, -1, -1):
            if self.stack[i][0] == tag:
                # Pop up to here
                self.stack = self.stack[:i]
                return
        self.errors.append(f"No matching start tag for </{tag}> at line {self.getpos()[0]}")

parser = TagChecker()
# Only parse before <script> to avoid JS string tags
html_only = content[:content.find('<script>')]
try:
    parser.feed(html_only)
    print("Parsed HTML successfully.")
    print("Errors:", parser.errors)
    print("Unclosed tags remaining on stack:", len(parser.stack))
    for t, pos in parser.stack[-10:]:
        print(f"  <{t}> opened at line {pos[0]}")
except Exception as e:
    print("Parser error:", e)
