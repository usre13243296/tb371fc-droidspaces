#!/usr/bin/env python3
"""Dependency-free documentation checks used locally and by the Pages workflow.

Checks:
  * relative Markdown links point to existing files;
  * local Markdown anchors resolve (GitHub-style heading slugs);
  * HTML local href/src targets exist, anchors and ids resolve, ids are unique;
  * HTML tag nesting, JSON-LD, canonical/meta/OG requirements for index pages;
  * sitemap.xml / robots.txt / required site files.

Usage: python3 scripts/check-docs.py
"""

from __future__ import annotations

import json
import re
import sys
import xml.etree.ElementTree as ET
from collections import defaultdict
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parent.parent
SITE = ROOT / "site"
BASE_PATH = "/tb371fc-droidspaces/"
BASE_URL = "https://usre13243296.github.io/tb371fc-droidspaces/"
REQUIRED_SITE_FILES = [
    "index.html",
    "install/index.html",
    "root/index.html",
    "compatibility/index.html",
    "troubleshooting/index.html",
    "en/index.html",
    "404.html",
    "robots.txt",
    "sitemap.xml",
    "llms.txt",
    "llms-full.txt",
    "assets/site.css",
    "assets/favicon.svg",
    "assets/og-cover.png",
]
REQUIRED_ROOT_FILES = [
    "README.md",
    "README.en.md",
    "CHANGELOG.md",
    "CONTRIBUTING.md",
    "SECURITY.md",
    "docs/README.md",
    "docs/getting-started/quick-start.md",
    "docs/getting-started/install.md",
    "docs/getting-started/root-apatch.md",
    "docs/getting-started/faq.md",
    "docs/reference/compatibility.md",
    "docs/reference/build.md",
    "docs/reference/notice.md",
    "docs/reference/apatch-migration.md",
    "docs/troubleshooting/video-green-screen.md",
    "docs/troubleshooting/ark-context-menu-hang.md",
    "docs/troubleshooting/pen-suspend.md",
    "docs/methodology/debug-desktop.md",
    "docs/methodology/video-vaapi.md",
    "docs/archive/release-post-v1.0.md",
    "configs/config-penoff.txt",
    "scripts/check-docs.py",
    ".github/workflows/pages.yml",
]
VOID_TAGS = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"}
ALLOWED_HTML_TAGS = {
    "html", "head", "body", "meta", "title", "link", "script", "style", "a", "header", "div", "span",
    "nav", "main", "section", "h1", "h2", "h3", "h4", "p", "strong", "em", "code", "pre", "ul", "ol",
    "li", "dl", "dt", "dd", "table", "thead", "tbody", "tr", "th", "td", "details", "summary", "footer",
    "article", "br", "small", "blockquote", "button", "aside", "time", "img", "hr",
}

errors: list[str] = []
warnings: list[str] = []


def rel(path: Path) -> str:
    try:
        return path.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return str(path)


def err(message: str) -> None:
    errors.append(message)


def warn(message: str) -> None:
    warnings.append(message)


# --------------------------------------------------------------------------- Markdown

HEADING_RE = re.compile(r"^(#{1,6})[ \t]+(.+?)[ \t]*#*[ \t]*$")
MD_LINK_RE = re.compile(r"!?\[[^\]\n]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")


def github_slug(text: str) -> str:
    text = re.sub(r"<[^>]+>", "", text)
    text = text.replace("`", "")
    text = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", text)
    text = text.strip().lower()
    text = re.sub(r"[^\w\u3400-\u9fff\- ]", "", text)
    return text.replace(" ", "-")


def markdown_without_fences(text: str) -> str:
    out: list[str] = []
    fence: str | None = None
    for line in text.splitlines():
        stripped = line.lstrip()
        m = re.match(r"(`{3,}|~{3,})", stripped)
        if m:
            token = m.group(1)
            if fence is None:
                fence = token[0]
                continue
            if token[0] == fence:
                fence = None
                continue
        if fence is None:
            out.append(line)
    return "\n".join(out)


def markdown_anchors(text: str) -> set[str]:
    seen: dict[str, int] = defaultdict(int)
    anchors: set[str] = set()
    fence = False
    for line in text.splitlines():
        if re.match(r"\s*(`{3,}|~{3,})", line):
            fence = not fence
            continue
        if fence:
            continue
        m = HEADING_RE.match(line)
        if not m:
            continue
        base = github_slug(m.group(2))
        count = seen[base]
        anchors.add(base if count == 0 else f"{base}-{count}")
        seen[base] += 1
    return anchors


def check_markdown() -> None:
    cache: dict[Path, set[str]] = {}
    for path in sorted(ROOT.rglob("*.md")):
        if any(part in {".git", "node_modules"} for part in path.parts):
            continue
        text = path.read_text(encoding="utf-8")
        fence_lines = [line for line in text.splitlines() if re.match(r"^\s*(`{3,}|~{3,})", line)]
        if len(fence_lines) % 2:
            err(f"{rel(path)}: unbalanced fenced code blocks ({len(fence_lines)} fence markers)")
        scanned = markdown_without_fences(text)
        for m in MD_LINK_RE.finditer(scanned):
            target = m.group(1).strip()
            if target.startswith(("http://", "https://", "mailto:", "tel:", "data:")):
                continue
            parts = urlsplit(target)
            raw_path = unquote(parts.path)
            fragment = unquote(parts.fragment)
            if not raw_path and not fragment:
                continue
            target_path = path if not raw_path else (path.parent / raw_path).resolve()
            try:
                target_path.relative_to(ROOT.resolve())
            except ValueError:
                err(f"{rel(path)}: link escapes repository: {target}")
                continue
            if not target_path.exists():
                err(f"{rel(path)}: broken link -> {target}")
                continue
            if fragment and target_path.suffix.lower() == ".md":
                if target_path not in cache:
                    cache[target_path] = markdown_anchors(target_path.read_text(encoding="utf-8"))
                if fragment not in cache[target_path]:
                    err(f"{rel(path)}: missing Markdown anchor #{fragment} in {rel(target_path)} (from {target})")


# --------------------------------------------------------------------------- HTML


class PageParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.ids: list[str] = []
        self.links: list[str] = []
        self.sources: list[str] = []
        self.stack: list[str] = []
        self.structural_errors: list[str] = []
        self.unknown_tags: list[str] = []
        self.h1_count = 0
        self.title_parts: list[str] = []
        self.in_title = False
        self.meta: dict[str, str] = {}
        self.lang = ""
        self.scripts: list[tuple[str, str]] = []
        self._script_type: str | None = None
        self._script_buf: list[str] = []
        self._script_stack_index: int | None = None
        self.canonical = ""
        self.stylesheets: list[str] = []
        self.has_viewport = False

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        tag = tag.lower()
        a = {k.lower(): (v or "") for k, v in attrs}
        if tag not in ALLOWED_HTML_TAGS:
            self.unknown_tags.append(tag)
        if "id" in a:
            self.ids.append(a["id"])
        if tag == "a" and a.get("href"):
            self.links.append(a["href"])
        if tag == "link" and a.get("href"):
            self.links.append(a["href"])
            rels = a.get("rel", "").split()
            if "canonical" in rels:
                self.canonical = a["href"]
            if "stylesheet" in rels:
                self.stylesheets.append(a["href"])
        if tag in {"img", "script", "source"} and a.get("src"):
            self.sources.append(a["src"])
        if tag == "meta":
            key = a.get("name") or a.get("property") or ""
            if key:
                self.meta[key.lower()] = a.get("content", "")
            if a.get("name", "").lower() == "viewport":
                self.has_viewport = True
        if tag == "html":
            self.lang = a.get("lang", "")
        if tag == "title":
            self.in_title = True
        if tag == "h1":
            self.h1_count += 1
        if tag == "script":
            self._script_type = a.get("type", "").lower()
            self._script_buf = []
            self._script_stack_index = len(self.stack)
        if tag not in VOID_TAGS:
            self.stack.append(tag)

    def handle_startendtag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        self.handle_starttag(tag, attrs)
        if tag.lower() not in VOID_TAGS:
            self.handle_endtag(tag)

    def handle_endtag(self, tag: str) -> None:
        tag = tag.lower()
        if tag == "title":
            self.in_title = False
        if tag == "script" and self._script_type is not None:
            self.scripts.append((self._script_type, "".join(self._script_buf).strip()))
            self._script_type = None
            self._script_buf = []
            self._script_stack_index = None
        if tag in VOID_TAGS:
            return
        if not self.stack:
            self.structural_errors.append(f"unexpected closing </{tag}>")
            return
        if self.stack[-1] != tag:
            self.structural_errors.append(f"closing </{tag}> but open stack ends with <{self.stack[-1]}>")
            if tag in self.stack:
                while self.stack and self.stack[-1] != tag:
                    self.stack.pop()
                if self.stack:
                    self.stack.pop()
        else:
            self.stack.pop()

    def handle_data(self, data: str) -> None:
        if self.in_title:
            self.title_parts.append(data)
        if self._script_type is not None:
            self._script_buf.append(data)


def parse_html(path: Path) -> tuple[PageParser, str]:
    text = path.read_text(encoding="utf-8")
    parser = PageParser()
    try:
        parser.feed(text)
        parser.close()
    except Exception as exc:  # noqa: BLE001
        err(f"{rel(path)}: HTML parse failed: {exc}")
    return parser, text


def resolve_html_target(page: Path, raw: str, ids_cache: dict[Path, set[str]]) -> bool:
    raw = raw.strip()
    if not raw or raw.startswith(("#", "mailto:", "tel:", "javascript:", "data:")):
        return True
    parts = urlsplit(raw)
    if parts.scheme or parts.netloc:
        return True
    decoded = unquote(parts.path)
    fragment = unquote(parts.fragment)
    if decoded.startswith(BASE_PATH):
        target = SITE / decoded[len(BASE_PATH):]
    elif decoded.startswith("/"):
        err(f"{rel(page)}: root-relative link outside site base: {raw}")
        return False
    else:
        target = page.parent / decoded if decoded else page
    if target.is_dir():
        target = target / "index.html"
    try:
        target.resolve().relative_to(ROOT.resolve())
    except ValueError:
        err(f"{rel(page)}: link escapes repository: {raw}")
        return False
    if not target.exists():
        err(f"{rel(page)}: broken local link -> {raw}")
        return False
    if fragment and target.suffix.lower() == ".html":
        if target.resolve() not in ids_cache:
            target_parser, _ = parse_html(target)
            ids_cache[target.resolve()] = set(target_parser.ids)
        if fragment not in ids_cache[target.resolve()]:
            err(f"{rel(page)}: missing HTML anchor #{fragment} in {rel(target)} (from {raw})")
            return False
    return True


def check_html() -> None:
    pages = sorted(SITE.rglob("*.html"))
    already = {p.resolve() for p in pages}
    parsers: dict[Path, PageParser] = {}
    texts: dict[Path, str] = {}
    for page in pages:
        parser, text = parse_html(page)
        parsers[page.resolve()] = parser
        texts[page.resolve()] = text
    ids_cache = {p.resolve(): set(ps.ids) for p, ps in parsers.items()}
    for page in pages:
        parser = parsers[page.resolve()]
        text = texts[page.resolve()]
        for issue in parser.structural_errors:
            err(f"{rel(page)}: {issue}")
        if parser.stack:
            err(f"{rel(page)}: unclosed tags remain: {parser.stack}")
        for tag in sorted(set(parser.unknown_tags)):
            err(f"{rel(page)}: unexpected HTML tag <{tag}> (unescaped '<' in code?)")
        dupes = sorted({i for i in parser.ids if parser.ids.count(i) > 1})
        if dupes:
            err(f"{rel(page)}: duplicate id(s): {', '.join(dupes)}")
        if parser.h1_count != 1:
            err(f"{rel(page)}: expected exactly one <h1>, found {parser.h1_count}")
        if not "".join(parser.title_parts).strip():
            err(f"{rel(page)}: missing <title>")
        if not parser.lang:
            err(f"{rel(page)}: missing <html lang>")
        if not parser.has_viewport:
            err(f"{rel(page)}: missing viewport meta")
        if page.name == "404.html":
            if parser.meta.get("robots", "").lower().find("noindex") < 0:
                err(f"{rel(page)}: 404 page should be noindex")
        else:
            desc = parser.meta.get("description", "")
            if len(desc) < 50:
                err(f"{rel(page)}: meta description missing or too short ({len(desc)} chars)")
            if not parser.canonical:
                err(f"{rel(page)}: missing canonical link")
            elif not parser.canonical.startswith(BASE_URL):
                err(f"{rel(page)}: canonical is outside the docs site: {parser.canonical}")
            if not parser.meta.get("og:image", ""):
                err(f"{rel(page)}: missing og:image")
            if not parser.meta.get("twitter:card", ""):
                err(f"{rel(page)}: missing twitter:card")
        for raw in parser.links + parser.sources + parser.stylesheets:
            resolve_html_target(page, raw, ids_cache)
        # Open Graph / Twitter images are absolute URLs; when on this site, ensure the file exists.
        for key, value in parser.meta.items():
            if key in {"og:image", "twitter:image"} and value.startswith(BASE_URL):
                image_file = SITE / value[len(BASE_URL):]
                if not image_file.exists():
                    err(f"{rel(page)}: {key} file does not exist: {value}")
        # JSON-LD
        for script_type, body in parser.scripts:
            if script_type != "application/ld+json":
                continue
            try:
                data = json.loads(body)
            except json.JSONDecodeError as exc:
                err(f"{rel(page)}: invalid JSON-LD: {exc}")
                continue
            if "@context" not in data or "@type" not in data and "@graph" not in data:
                err(f"{rel(page)}: JSON-LD lacks @context/@type/@graph")
        if "http://" in text and "http://www.w3.org" not in text and "http://www.sitemaps.org" not in text:
            warn(f"{rel(page)}: contains an http:// URL")


# --------------------------------------------------------------------------- site metadata


def check_site_metadata() -> None:
    for r in REQUIRED_ROOT_FILES:
        if not (ROOT / r).is_file():
            err(f"required file missing: {r}")
    for r in REQUIRED_SITE_FILES:
        if not (SITE / r).is_file():
            err(f"required site file missing: site/{r}")

    robots = (SITE / "robots.txt").read_text(encoding="utf-8")
    if "Sitemap: " not in robots or "sitemap.xml" not in robots:
        err("robots.txt does not declare the sitemap")
    if "Allow: /" not in robots:
        err("robots.txt does not allow crawling")

    try:
        tree = ET.parse(SITE / "sitemap.xml")
    except ET.ParseError as exc:
        err(f"sitemap.xml is not well-formed: {exc}")
        return
    ns = {"s": "http://www.sitemaps.org/schemas/sitemap/0.9", "x": "http://www.w3.org/1999/xhtml"}
    locs = [e.text or "" for e in tree.getroot().findall("s:url/s:loc", ns)]
    if not locs:
        err("sitemap.xml has no URLs")
    sitemap_pages: set[Path] = set()
    for loc in locs:
        if not loc.startswith(BASE_URL):
            err(f"sitemap URL is outside site: {loc}")
            continue
        suffix = loc[len(BASE_URL):]
        local = SITE / suffix / "index.html" if suffix.endswith("/") or not suffix else SITE / suffix
        if not local.exists():
            err(f"sitemap URL has no local page: {loc}")
        sitemap_pages.add(local.resolve())
    for page in SITE.rglob("index.html"):
        if page.resolve() not in sitemap_pages:
            err(f"index page missing from sitemap: {rel(page)}")

    # llms.txt / llms-full.txt should reference the core pages.
    for name in ("llms.txt", "llms-full.txt"):
        body = (SITE / name).read_text(encoding="utf-8")
        for needle in ("Lenovo TB371FC", "ZUI 16.0.474", "Droidspaces", "APatch", "droidspaces123"):
            if needle not in body:
                err(f"site/{name}: missing key fact/string: {needle}")
        if "SysVIPC" in body and "SYSVIPC" not in body:
            warn(f"site/{name}: unusual SysVIPC casing")
        for url in re.findall(r"https://usre13243296\.github\.io/tb371fc-droidspaces/[^\s)>]*", body):
            suffix = url[len(BASE_URL):].split("#")[0]
            if not suffix or suffix.endswith("/"):
                local = SITE / suffix / "index.html"
            else:
                local = SITE / suffix
            if not local.exists():
                err(f"site/{name}: dead site URL {url}")


# --------------------------------------------------------------------------- main


def main() -> int:
    check_markdown()
    check_html()
    check_site_metadata()

    for w in warnings:
        print(f"WARN  {w}")
    for e in errors:
        print(f"FAIL  {e}")

    html_files = len(list(SITE.rglob("*.html")))
    md_files = len(list(ROOT.rglob("*.md")))
    if errors:
        print(f"\n{len(errors)} error(s), {len(warnings)} warning(s) — checked {md_files} Markdown and {html_files} HTML files.")
        return 1
    print(f"OK — checked {md_files} Markdown and {html_files} HTML files; links, anchors, JSON-LD, sitemap, robots and llms files look consistent.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
