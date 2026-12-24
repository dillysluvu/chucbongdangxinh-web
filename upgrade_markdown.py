#!/usr/bin/env python3
"""Nâng cấp thư mục christmas_gift/ sang chế độ soạn thư Markdown tự do.

Tính năng chính:
  - Tự động sao lưu index.html, settings.html và data/gifts_config.js trước khi sửa.
  - Tự động dò cấu trúc data/gifts_config.js, tên biến toàn cục và khóa localStorage
    từ các file hiện có trong thư mục christmas_gift/.
  - Chuyển dữ liệu thư cũ (title + content/message/body) sang Markdown tự do:
    gộp tiêu đề cũ thành `# Tiêu đề` (nếu có) và bỏ ràng buộc ô tiêu đề riêng.
    Dùng --no-merge-title nếu không muốn gộp tiêu đề cũ vào nội dung.
  - Tạo assets/markdown-letter.css & assets/markdown-letter.js (zero-dependency,
    chạy offline, tự tương thích nền sáng/tối, giữ nguyên số dòng trống khi Enter
    nhiều lần, hỗ trợ ảnh chèn trực tiếp trong Markdown và ẩn tiêu đề rỗng).
  - Nâng cấp settings.html thành trình soạn Markdown có xem trước trực tiếp,
    chèn ảnh từ máy/URL, thanh công cụ gọn gàng, lưu/xuất/nhập sao lưu.
  - Gắn nhẹ markdown-letter.css/js vào index.html (an toàn, chạy lại không bị trùng).

Cách dùng:
  python upgrade_markdown.py
  python upgrade_markdown.py --dir ./christmas_gift
  python upgrade_markdown.py --no-merge-title
  python upgrade_markdown.py --restore
  python upgrade_markdown.py --open
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import shutil
import subprocess
import sys
import webbrowser
from pathlib import Path
from typing import Any

MARKER_CSS_START = "<!-- GIFT_MD_CSS_START -->"
MARKER_CSS_END = "<!-- GIFT_MD_CSS_END -->"
MARKER_JS_START = "<!-- GIFT_MD_JS_START -->"
MARKER_JS_END = "<!-- GIFT_MD_JS_END -->"
BACKUP_PREFIX = "_backup_before_md_"

BODY_KEY_CANDIDATES = (
    "markdown",
    "content",
    "message",
    "body",
    "text",
    "letter",
    "desc",
    "description",
)
TITLE_KEY_CANDIDATES = ("title", "heading", "header", "subject", "headline")
LABEL_KEY_CANDIDATES = (
    "label",
    "name",
    "tab",
    "tag",
    "badge",
    "boxName",
    "buttonLabel",
    "shortTitle",
)
IMAGE_KEY_CANDIDATES = (
    "image",
    "photo",
    "img",
    "imageUrl",
    "photoUrl",
    "src",
    "picture",
    "cover",
)
CAPTION_KEY_CANDIDATES = (
    "caption",
    "imageCaption",
    "photoCaption",
    "note",
    "subtext",
    "alt",
)
COLOR_KEY_CANDIDATES = ("color", "accent", "themeColor", "hex", "boxColor")
GIFTS_KEY_CANDIDATES = ("gifts", "boxes", "presents", "items", "letters", "cards", "data")
NOISE_STORAGE_WORDS = (
    "mute",
    "muted",
    "audio",
    "volume",
    "sound",
    "visited",
    "opened",
    "seen",
    "intro",
    "lang",
    "theme",
)


# ---------------------------------------------------------------------------
# Assets: markdown-letter.css & markdown-letter.js (zero-dependency, offline)
# ---------------------------------------------------------------------------

MARKDOWN_CSS = r"""/* Phong cách thư Markdown - tự thích ứng nền tối / nền sáng */
.md-doc {
  font-family: "Be Vietnam Pro", "Inter", system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
  font-size: 15.5px;
  line-height: 1.75;
  letter-spacing: 0.005em;
  white-space: normal !important;
  word-wrap: break-word;
  overflow-wrap: anywhere;
  text-align: left;
}

.md-theme-dark {
  --md-text: rgba(247, 244, 239, 0.92);
  --md-muted: rgba(226, 222, 214, 0.68);
  --md-heading: #fff5df;
  --md-accent: #f3c46b;
  --md-rose: #ff9ab5;
  --md-border: rgba(255, 232, 185, 0.22);
  --md-soft-bg: rgba(255, 255, 255, 0.06);
  --md-quote-bg: rgba(255, 198, 128, 0.07);
  --md-mark-bg: rgba(243, 196, 107, 0.28);
  --md-mark-text: #fff7df;
  --md-code-bg: rgba(255, 255, 255, 0.1);
}

.md-theme-light {
  --md-text: #31282b;
  --md-muted: #6c5d61;
  --md-heading: #4b1f2c;
  --md-accent: #b85b35;
  --md-rose: #c74a6f;
  --md-border: rgba(135, 86, 74, 0.22);
  --md-soft-bg: rgba(90, 52, 58, 0.055);
  --md-quote-bg: rgba(199, 74, 111, 0.06);
  --md-mark-bg: rgba(255, 218, 130, 0.62);
  --md-mark-text: #3b2218;
  --md-code-bg: rgba(75, 31, 44, 0.08);
}

.md-doc {
  color: var(--md-text);
}

.md-doc > :first-child {
  margin-top: 0 !important;
}

.md-doc > :last-child {
  margin-bottom: 0 !important;
}

.md-doc .md-h1,
.md-doc .md-h2,
.md-doc .md-h3,
.md-doc .md-h4,
.md-doc .md-h5,
.md-doc .md-h6 {
  font-family: "Playfair Display", "Cormorant Garamond", Georgia, "Times New Roman", serif;
  color: var(--md-heading);
  font-weight: 700;
  line-height: 1.3;
  letter-spacing: -0.01em;
}

.md-doc .md-h1 {
  font-size: clamp(1.5rem, 3.2vw, 1.95rem);
  margin: 1.15em 0 0.5em;
}

.md-doc .md-h2 {
  font-size: clamp(1.26rem, 2.5vw, 1.52rem);
  margin: 1.05em 0 0.45em;
}

.md-doc .md-h3 {
  font-size: 1.15rem;
  margin: 0.95em 0 0.4em;
  color: var(--md-accent);
}

.md-doc .md-h4,
.md-doc .md-h5,
.md-doc .md-h6 {
  font-size: 1rem;
  font-family: inherit;
  margin: 0.85em 0 0.35em;
  text-transform: uppercase;
  letter-spacing: 0.06em;
  color: var(--md-muted);
}

.md-doc .md-p {
  margin: 0 0 0.9em;
}

.md-doc .md-spacer {
  height: 1.1em;
  width: 100%;
}

.md-doc strong {
  color: var(--md-heading);
  font-weight: 700;
}

.md-doc em {
  font-style: italic;
}

.md-doc del {
  opacity: 0.65;
  text-decoration: line-through;
}

.md-doc .md-mark {
  background: var(--md-mark-bg);
  color: var(--md-mark-text);
  padding: 0.08em 0.35em;
  border-radius: 5px;
}

.md-doc .md-link {
  color: var(--md-accent);
  text-decoration: underline;
  text-underline-offset: 3px;
  text-decoration-thickness: 1px;
  transition: opacity 0.2s ease;
}

.md-doc .md-link:hover {
  opacity: 0.8;
}

.md-doc .md-quote {
  margin: 0.95em 0;
  padding: 0.7em 1em;
  border-left: 3px solid var(--md-rose);
  background: var(--md-quote-bg);
  border-radius: 0 10px 10px 0;
  font-style: italic;
  color: var(--md-muted);
}

.md-doc .md-quote > :first-child {
  margin-top: 0;
}

.md-doc .md-quote > :last-child {
  margin-bottom: 0;
}

.md-doc .md-list {
  margin: 0.65em 0 0.95em;
  padding-left: 1.45em;
}

.md-doc .md-list li {
  margin: 0.32em 0;
}

.md-doc .md-list li.md-task {
  list-style: none;
  margin-left: -1.35em;
  display: flex;
  align-items: flex-start;
  gap: 0.5em;
}

.md-doc .md-check {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 1.1em;
  height: 1.1em;
  margin-top: 0.28em;
  border: 1.5px solid var(--md-border);
  border-radius: 4px;
  font-size: 0.75em;
  flex-shrink: 0;
}

.md-doc .md-check.is-done {
  background: var(--md-rose);
  border-color: var(--md-rose);
  color: #fff;
}

.md-doc .md-hr {
  display: flex;
  align-items: center;
  gap: 0.75em;
  margin: 1.25em 0;
  color: var(--md-accent);
  font-size: 0.85em;
  opacity: 0.8;
}

.md-doc .md-hr::before,
.md-doc .md-hr::after {
  content: "";
  flex: 1;
  height: 1px;
  background: var(--md-border);
}

.md-doc .md-code {
  font-family: "JetBrains Mono", "Fira Code", Consolas, monospace;
  font-size: 0.86em;
  background: var(--md-code-bg);
  padding: 0.14em 0.4em;
  border-radius: 5px;
}

.md-doc .md-pre {
  margin: 0.9em 0;
  padding: 0.85em 1em;
  background: var(--md-soft-bg);
  border: 1px solid var(--md-border);
  border-radius: 10px;
  overflow-x: auto;
}

.md-doc .md-pre code {
  font-family: "JetBrains Mono", "Fira Code", Consolas, monospace;
  font-size: 0.86em;
  line-height: 1.55;
  white-space: pre;
}

.md-doc .md-figure {
  margin: 1.1em auto;
  text-align: center;
}

.md-doc .md-figure img {
  max-width: 100%;
  max-height: 360px;
  width: auto;
  height: auto;
  border-radius: 12px;
  border: 1px solid var(--md-border);
  box-shadow: 0 10px 26px rgba(0, 0, 0, 0.22);
  cursor: zoom-in;
  display: block;
  margin: 0 auto;
}

.md-doc .md-figure figcaption {
  margin-top: 0.45em;
  font-size: 0.84em;
  font-style: italic;
  color: var(--md-muted);
}

.md-doc .md-inline-img {
  max-width: 100%;
  max-height: 220px;
  border-radius: 8px;
  vertical-align: middle;
  cursor: zoom-in;
}

.md-doc .md-align-center {
  text-align: center;
}

.md-doc .md-align-right {
  text-align: right;
}

.md-doc .md-align-left {
  text-align: left;
}

.md-doc .md-callout {
  margin: 1em 0;
  padding: 0.85em 1em;
  border: 1px solid var(--md-border);
  background: var(--md-soft-bg);
  border-radius: 12px;
}

.md-doc .md-callout > :first-child {
  margin-top: 0;
}

.md-doc .md-callout > :last-child {
  margin-bottom: 0;
}

.md-doc .md-table-wrap {
  margin: 1em 0;
  overflow-x: auto;
}

.md-doc .md-table {
  width: 100%;
  border-collapse: collapse;
  font-size: 0.92em;
}

.md-doc .md-table th,
.md-doc .md-table td {
  border: 1px solid var(--md-border);
  padding: 0.45em 0.65em;
  text-align: left;
}

.md-doc .md-table th {
  background: var(--md-soft-bg);
  color: var(--md-heading);
  font-weight: 600;
}

.md-letter-host {
  white-space: normal !important;
}

/* Hộp phóng to ảnh trong thư */
.md-lightbox {
  position: fixed;
  inset: 0;
  z-index: 99999;
  background: rgba(8, 10, 18, 0.88);
  backdrop-filter: blur(8px);
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 24px;
  cursor: zoom-out;
  animation: mdFadeIn 0.18s ease;
}

.md-lightbox img {
  max-width: 92vw;
  max-height: 88vh;
  border-radius: 14px;
  box-shadow: 0 20px 60px rgba(0, 0, 0, 0.55);
}

@keyframes mdFadeIn {
  from { opacity: 0; }
  to { opacity: 1; }
}
"""

MARKDOWN_JS = r"""/* Trình kết xuất Markdown gọn nhẹ, chạy offline, an toàn XSS */
(function () {
  "use strict";

  const EXCLUDED_TAGS = new Set([
    "HTML", "BODY", "HEAD", "SCRIPT", "STYLE", "TEXTAREA", "INPUT",
    "BUTTON", "TITLE", "OPTION", "SELECT", "CANVAS", "SVG", "NOSCRIPT",
    "IFRAME", "VIDEO", "AUDIO"
  ]);
  const INTERACTIVE_DESCENDANTS = "button, input, textarea, select, canvas, svg, video, audio";

  function escapeHtml(text) {
    return String(text || "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  function safeUrl(raw) {
    const u = String(raw || "").trim();
    if (!u) return "";
    if (/^(javascript|vbscript):/i.test(u)) return "";
    if (/^data:/i.test(u) && !/^data:image\/(png|jpe?g|gif|webp|avif);base64,/i.test(u)) return "";
    if (/^(https?:|mailto:|\/|\.\/|\.\.\/|assets\/|images\/|data:image\/)/i.test(u)) return u;
    if (!/^[a-z][a-z0-9+.-]*:/i.test(u)) return u;
    return "";
  }

  function resolveImageUrl(raw, mdImages) {
    const u = String(raw || "").trim();
    if (u.startsWith("@") && mdImages && typeof mdImages === "object") {
      const key = u.slice(1);
      if (mdImages[key]) return safeUrl(mdImages[key]);
    }
    return safeUrl(u);
  }

  function renderInline(src, mdImages) {
    const tokens = [];
    const stash = (html) => {
      const id = tokens.length;
      tokens.push(html);
      return "\uE000" + id + "\uE001";
    };

    let text = String(src || "");

    // 1. Mã nội dòng `code`
    text = text.replace(/`([^`\n]+)`/g, (_, code) => {
      return stash('<code class="md-code">' + escapeHtml(code) + "</code>");
    });

    // 2. Ảnh nội dòng ![mô tả](đường-dẫn)
    text = text.replace(/!\[([^\]]*)\]\(([^)\s]+)(?:\s+"([^"]*)")?\)/g, (_, alt, url, title) => {
      const resolved = resolveImageUrl(url, mdImages);
      if (!resolved) return escapeHtml(alt || "");
      const titleAttr = title ? ' title="' + escapeHtml(title) + '"' : "";
      return stash(
        '<img class="md-inline-img" src="' + escapeHtml(resolved) +
        '" alt="' + escapeHtml(alt) + '"' + titleAttr + ' loading="lazy">'
      );
    });

    // 3. Liên kết [nhãn](url)
    text = text.replace(/\[([^\]]+)\]\(([^)\s]+)(?:\s+"([^"]*)")?\)/g, (_, label, url, title) => {
      const resolved = safeUrl(url);
      if (!resolved) return escapeHtml(label);
      const titleAttr = title ? ' title="' + escapeHtml(title) + '"' : "";
      const inner = renderInline(label, mdImages);
      return stash(
        '<a class="md-link" href="' + escapeHtml(resolved) + '"' + titleAttr +
        ' target="_blank" rel="noopener noreferrer">' + inner + "</a>"
      );
    });

    // 4. Thoát HTML còn lại để chống XSS
    text = escapeHtml(text);

    // 5. Định dạng chữ
    text = text.replace(/\*\*\*([^*\n]+?)\*\*\*/g, "<strong><em>$1</em></strong>");
    text = text.replace(/___([^_\n]+?)___/g, "<strong><em>$1</em></strong>");
    text = text.replace(/\*\*([^*\n]+?)\*\*/g, "<strong>$1</strong>");
    text = text.replace(/(^|[^\w])__([^_\n]+?)__(?=[^\w]|$)/g, "$1<strong>$2</strong>");
    text = text.replace(/\*([^*\n]+?)\*/g, (m, inner) => {
      if (/^\s|\s$/.test(inner)) return m;
      return "<em>" + inner + "</em>";
    });
    text = text.replace(/(^|[^\w])_([^_\n]+?)_(?=[^\w]|$)/g, (m, pre, inner) => {
      if (/^\s|\s$/.test(inner)) return m;
      return pre + "<em>" + inner + "</em>";
    });
    text = text.replace(/~~([^~\n]+?)~~/g, "<del>$1</del>");
    text = text.replace(/==([^=\n]+?)==/g, '<mark class="md-mark">$1</mark>');

    // 6. Khôi phục token (lặp tối đa 2 lần phòng trường hợp lồng nhau)
    for (let pass = 0; pass < 2; pass++) {
      text = text.replace(/\uE000(\d+)\uE001/g, (_, idx) => tokens[Number(idx)] ?? "");
    }
    return text;
  }

  function isHr(line) {
    return /^\s*(?:---+|\*\*\*+|___+)\s*$/.test(line);
  }

  function isHeading(line) {
    return /^\s{0,3}(#{1,6})\s+(.*?)\s*$/.exec(line);
  }

  function isBlockquote(line) {
    return /^\s{0,3}>\s?(.*)$/.test(line);
  }

  function isStandaloneImage(line) {
    return /^\s*!\[([^\]]*)\]\(([^)\s]+)(?:\s+"([^"]*)")?\)\s*$/.exec(line);
  }

  function isListLine(line) {
    return /^(\s*)(?:([-*+])|(\d+)\.)\s+(.*)$/.exec(line);
  }

  function isTableSep(line) {
    return /^\s*\|?\s*:?-{2,}:?\s*(?:\|\s*:?-{2,}:?\s*)+\|?\s*$/.test(line);
  }

  function splitTableRow(line) {
    let s = line.trim();
    if (s.startsWith("|")) s = s.slice(1);
    if (s.endsWith("|")) s = s.slice(0, -1);
    return s.split("|").map((c) => c.trim());
  }

  function parseListBlock(lines, startIdx, mdImages) {
    let i = startIdx;
    const items = [];
    while (i < lines.length) {
      const m = isListLine(lines[i]);
      if (!m) break;
      const indent = m[1].replace(/\t/g, "  ").length;
      const ordered = Boolean(m[3]);
      const content = m[4];
      items.push({ indent, ordered, content });
      i++;
    }

    let html = "";
    const stack = [];
    for (const item of items) {
      const tag = item.ordered ? "ol" : "ul";
      while (stack.length && item.indent < stack[stack.length - 1].indent) {
        html += "</li></" + stack.pop().tag + ">";
      }
      if (!stack.length || item.indent > stack[stack.length - 1].indent) {
        html += '<' + tag + ' class="md-list">';
        stack.push({ indent: item.indent, tag });
      } else if (tag !== stack[stack.length - 1].tag) {
        html += "</li></" + stack.pop().tag + '><' + tag + ' class="md-list">';
        stack.push({ indent: item.indent, tag });
      } else {
        html += "</li>";
      }

      const taskMatch = /^\[( |x|X)\]\s+(.*)$/.exec(item.content);
      if (taskMatch && !item.ordered) {
        const done = taskMatch[1].toLowerCase() === "x";
        html += '<li class="md-task"><span class="md-check' + (done ? " is-done" : "") + '">' +
          (done ? "&#10003;" : "") + "</span><span>" + renderInline(taskMatch[2], mdImages) + "</span>";
      } else {
        html += "<li>" + renderInline(item.content, mdImages);
      }
    }
    while (stack.length) {
      html += "</li></" + stack.pop().tag + ">";
    }
    return { html, nextIdx: i };
  }

  function parseBlocks(raw, mdImages) {
    const lines = String(raw || "").replace(/\r\n?/g, "\n").split("\n");
    const out = [];
    let i = 0;

    while (i < lines.length) {
      const line = lines[i];

      // 1. Dòng trống: 1 dòng ngăn đoạn; từ 2 dòng trống trở lên giữ nguyên khoảng cách dọc!
      if (line.trim() === "") {
        let blankCount = 0;
        while (i < lines.length && lines[i].trim() === "") {
          blankCount++;
          i++;
        }
        if (blankCount >= 2 && out.length > 0 && i < lines.length) {
          const extra = Math.min(blankCount - 1, 8);
          for (let s = 0; s < extra; s++) {
            out.push('<div class="md-spacer" aria-hidden="true"></div>');
          }
        } else if (out.length === 0 && blankCount >= 1 && i < lines.length) {
          const extra = Math.min(blankCount, 6);
          for (let s = 0; s < extra; s++) {
            out.push('<div class="md-spacer" aria-hidden="true"></div>');
          }
        }
        continue;
      }

      // 2. Khối mã ``` ... ```
      const fence = /^\s*```([\w-]*)\s*$/.exec(line);
      if (fence) {
        const buf = [];
        i++;
        while (i < lines.length && !/^\s*```\s*$/.test(lines[i])) {
          buf.push(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        out.push('<pre class="md-pre"><code>' + escapeHtml(buf.join("\n")) + "</code></pre>");
        continue;
      }

      // 3. Khối căn lề / khung ghi chú :::center | :::right | :::left | :::note
      const containerOpen = /^\s*:::\s*(center|right|left|note)\s*$/i.exec(line);
      if (containerOpen) {
        const kind = containerOpen[1].toLowerCase();
        const buf = [];
        i++;
        let depth = 1;
        while (i < lines.length) {
          if (/^\s*:::\s*(center|right|left|note)\s*$/i.test(lines[i])) depth++;
          else if (/^\s*:::\s*$/.test(lines[i])) {
            depth--;
            if (depth === 0) { i++; break; }
          }
          buf.push(lines[i]);
          i++;
        }
        const innerHtml = parseBlocks(buf.join("\n"), mdImages);
        const cls = kind === "note" ? "md-callout" : "md-align-" + kind;
        out.push('<div class="' + cls + '">' + innerHtml + "</div>");
        continue;
      }

      // 4. Tiêu đề #, ##, ###...
      const h = isHeading(line);
      if (h) {
        const level = h[1].length;
        const body = h[2].replace(/\s+#+\s*$/, "");
        out.push('<h' + level + ' class="md-h' + level + '">' + renderInline(body, mdImages) + "</h" + level + ">");
        i++;
        continue;
      }

      // 5. Đường kẻ ngang --- / ***
      if (isHr(line)) {
        out.push('<div class="md-hr" role="separator"><span>&#10022;</span></div>');
        i++;
        continue;
      }

      // 6. Trích dẫn >
      if (isBlockquote(line)) {
        const buf = [];
        while (i < lines.length && isBlockquote(lines[i])) {
          buf.push(lines[i].replace(/^\s{0,3}>\s?/, ""));
          i++;
        }
        out.push('<blockquote class="md-quote">' + parseBlocks(buf.join("\n"), mdImages) + "</blockquote>");
        continue;
      }

      // 7. Bảng Markdown
      if (line.includes("|") && i + 1 < lines.length && isTableSep(lines[i + 1])) {
        const headers = splitTableRow(line);
        i += 2;
        let tbl = '<div class="md-table-wrap"><table class="md-table"><thead><tr>';
        for (const col of headers) tbl += "<th>" + renderInline(col, mdImages) + "</th>";
        tbl += "</tr></thead><tbody>";
        while (i < lines.length && lines[i].includes("|") && lines[i].trim() !== "") {
          const cells = splitTableRow(lines[i]);
          tbl += "<tr>";
          for (let c = 0; c < headers.length; c++) {
            tbl += "<td>" + renderInline(cells[c] || "", mdImages) + "</td>";
          }
          tbl += "</tr>";
          i++;
        }
        tbl += "</tbody></table></div>";
        out.push(tbl);
        continue;
      }

      // 8. Ảnh đứng riêng 1 dòng
      const img = isStandaloneImage(line);
      if (img) {
        const alt = img[1];
        const resolved = resolveImageUrl(img[2], mdImages);
        const title = img[3];
        if (resolved) {
          const cap = title || alt;
          const capHtml = cap ? "<figcaption>" + escapeHtml(cap) + "</figcaption>" : "";
          out.push(
            '<figure class="md-figure"><img src="' + escapeHtml(resolved) +
            '" alt="' + escapeHtml(alt) + '" loading="lazy">' + capHtml + "</figure>"
          );
        }
        i++;
        continue;
      }

      // 9. Danh sách
      if (isListLine(line)) {
        const res = parseListBlock(lines, i, mdImages);
        out.push(res.html);
        i = res.nextIdx;
        continue;
      }

      // 10. Đoạn văn thông thường (Enter 1 lần = xuống dòng <br>)
      const para = [];
      while (
        i < lines.length &&
        lines[i].trim() !== "" &&
        !isHeading(lines[i]) &&
        !isHr(lines[i]) &&
        !isBlockquote(lines[i]) &&
        !isListLine(lines[i]) &&
        !isStandaloneImage(lines[i]) &&
        !/^\s*```/.test(lines[i]) &&
        !/^\s*:::\s*(center|right|left|note)\s*$/i.test(lines[i]) &&
        !(lines[i].includes("|") && i + 1 < lines.length && isTableSep(lines[i + 1]))
      ) {
        para.push(renderInline(lines[i], mdImages));
        i++;
      }
      if (para.length) {
        out.push('<p class="md-p">' + para.join("<br>") + "</p>");
      }
    }

    return out.join("\n");
  }

  function parseMarkdown(raw, mdImages) {
    return parseBlocks(raw, mdImages || {});
  }

  // Hỗ trợ phóng to ảnh khi bấm vào trong lá thư
  function openLightbox(src, alt) {
    const existing = document.querySelector(".md-lightbox");
    if (existing) existing.remove();
    const box = document.createElement("div");
    box.className = "md-lightbox";
    const img = document.createElement("img");
    img.src = src;
    img.alt = alt || "";
    box.appendChild(img);
    box.addEventListener("click", (e) => {
      e.stopPropagation();
      box.remove();
    });
    document.addEventListener("keydown", function escHandler(e) {
      if (e.key === "Escape") {
        box.remove();
        document.removeEventListener("keydown", escHandler);
      }
    });
    document.body.appendChild(box);
  }

  document.addEventListener("click", (e) => {
    const target = e.target;
    if (target && target.tagName === "IMG" && target.closest(".md-doc")) {
      e.stopPropagation();
      openLightbox(target.currentSrc || target.src, target.alt);
    }
  });

  // Expose API công khai cho settings.html & các script khác
  window.GiftMarkdown = {
    parse: parseMarkdown,
    renderInto: function (el, raw, mdImages, themeHint) {
      if (!el) return;
      const theme = themeHint === "light" ? "md-theme-light" : "md-theme-dark";
      el.innerHTML = '<div class="md-doc ' + theme + '">' + parseMarkdown(raw, mdImages) + "</div>";
    }
  };

  // --- Tự động tích hợp không xâm lấn vào index.html ---
  const meta = window.__GIFT_MD_META__;
  if (!meta || meta.disableAutoPatch) return;

  function compact(s) {
    return String(s || "").replace(/\s+/g, "").toLowerCase();
  }

  function extractGifts(cfg) {
    if (!cfg) return [];
    if (Array.isArray(cfg)) return cfg;
    if (meta.giftsKey && Array.isArray(cfg[meta.giftsKey])) return cfg[meta.giftsKey];
    for (const k of ["gifts", "boxes", "presents", "items", "letters", "cards", "data"]) {
      if (Array.isArray(cfg[k])) return cfg[k];
    }
    return [];
  }

  function loadLiveGifts() {
    let rawCfg = null;
    if (meta.storageKey) {
      try {
        const stored = localStorage.getItem(meta.storageKey);
        if (stored) rawCfg = JSON.parse(stored);
      } catch (_) {}
    }
    const baseCfg = meta.globalVar ? window[meta.globalVar] : null;
    const fromStorage = extractGifts(rawCfg);
    if (fromStorage.length) return fromStorage;
    return extractGifts(baseCfg);
  }

  function getGiftBody(g) {
    if (!g || typeof g !== "object") return "";
    if (typeof g.markdown === "string") return g.markdown;
    if (meta.bodyKey && typeof g[meta.bodyKey] === "string") return g[meta.bodyKey];
    for (const k of ["content", "message", "body", "text", "letter", "desc"]) {
      if (typeof g[k] === "string") return g[k];
    }
    return "";
  }

  function getGiftTitle(g) {
    if (!g || typeof g !== "object") return "";
    if (meta.titleKey && typeof g[meta.titleKey] === "string") return g[meta.titleKey];
    for (const k of ["title", "heading", "header", "subject"]) {
      if (typeof g[k] === "string") return g[k];
    }
    return "";
  }

  function detectTheme(el) {
    let cur = el;
    while (cur && cur !== document.documentElement) {
      const bg = getComputedStyle(cur).backgroundColor;
      const m = /rgba?\((\d+),\s*(\d+),\s*(\d+)(?:,\s*([0-9.]+))?\)/.exec(bg || "");
      if (m) {
        const alpha = m[4] === undefined ? 1 : parseFloat(m[4]);
        if (alpha > 0.35) {
          const r = Number(m[1]), g = Number(m[2]), b = Number(m[3]);
          const lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
          return lum > 0.56 ? "md-theme-light" : "md-theme-dark";
        }
      }
      cur = cur.parentElement;
    }
    return "md-theme-dark";
  }

  function firstHeadingText(rawMd) {
    const lines = String(rawMd || "").replace(/\r\n?/g, "\n").split("\n");
    for (const line of lines) {
      if (!line.trim()) continue;
      const m = /^\s{0,3}#{1,6}\s+(.*?)\s*$/.exec(line);
      return m ? m[1].replace(/\s+#+\s*$/, "").trim() : "";
    }
    return "";
  }

  function findModalScope(bodyEl) {
    let cur = bodyEl.parentElement;
    let fallback = cur;
    for (let depth = 0; depth < 3 && cur && cur !== document.body; depth++) {
      const idCls = (cur.id + " " + (cur.className || "")).toString().toLowerCase();
      const role = (cur.getAttribute && cur.getAttribute("role")) || "";
      if (role === "dialog" || /(modal|dialog|card|letter|popup|sheet|gift-box|gift-content)/.test(idCls)) {
        return cur;
      }
      if (cur.querySelector("h1, h2, h3, h4, [class*='title' i], [id*='title' i]")) {
        fallback = cur;
      }
      cur = cur.parentElement;
    }
    return fallback;
  }

  function hideRedundantTitle(bodyEl, gift, rawBody) {
    if (!bodyEl) return;
    const shouldHide = gift.mdHideTitle !== false;
    const scope = findModalScope(bodyEl);
    if (!scope) return;
    const headingSel = "h1, h2, h3, h4, [class*='title' i], [id*='title' i], [class*='heading' i]";
    const candidates = Array.from(scope.querySelectorAll(headingSel));
    const mdFirstH = firstHeadingText(rawBody).toLowerCase();
    const gTitle = getGiftTitle(gift).trim().toLowerCase();

    for (const h of candidates) {
      if (h === bodyEl || bodyEl.contains(h) || h.contains(bodyEl)) continue;
      if (h.closest("button, .md-doc")) continue;
      if (h.querySelector("button, img, input")) continue;
      const t = (h.textContent || "").trim().toLowerCase();
      const empty = t.length === 0;
      const duplicateWithMd = mdFirstH && t === mdFirstH;
      const matchesEmptyTitleMode = shouldHide && (!gTitle || t === gTitle);
      if (empty || duplicateWithMd || (matchesEmptyTitleMode && h.tagName.match(/^H[1-4]$/))) {
        if (shouldHide || empty || duplicateWithMd) {
          h.dataset.mdHiddenTitle = "1";
          h.style.display = "none";
        }
      } else if (h.dataset.mdHiddenTitle === "1" && !shouldHide && t.length > 0) {
        h.style.display = "";
        delete h.dataset.mdHiddenTitle;
      }
    }
  }

  function scanAndUpgrade() {
    const gifts = loadLiveGifts();
    if (!gifts.length) return;

    const entries = gifts
      .map((g, idx) => ({
        gift: g,
        idx,
        raw: getGiftBody(g),
        sig: compact(getGiftBody(g))
      }))
      .filter((e) => e.sig.length > 0);
    if (!entries.length) return;

    const sigMap = new Map();
    for (const e of entries) {
      sigMap.set(e.sig, e);
    }

    const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_ELEMENT);
    const matched = [];
    let node;
    while ((node = walker.nextNode())) {
      if (EXCLUDED_TAGS.has(node.tagName)) continue;
      if (node.closest(".md-doc")) continue;
      if (node.querySelector(INTERACTIVE_DESCENDANTS)) continue;
      const txt = compact(node.textContent);
      if (!txt || !sigMap.has(txt)) continue;
      matched.push({ el: node, entry: sigMap.get(txt) });
    }

    // Chỉ giữ phần tử sâu nhất để không ghi đè vỏ modal bên ngoài
    const deepest = matched.filter(
      (cand) => !matched.some((other) => other !== cand && cand.el.contains(other.el))
    );

    for (const { el, entry } of deepest) {
      if (el.firstElementChild && el.firstElementChild.classList.contains("md-doc")) continue;
      const theme = detectTheme(el);
      el.classList.add("md-letter-host");
      el.innerHTML =
        '<div class="md-doc ' + theme + '" data-gift-idx="' + entry.idx + '">' +
        parseMarkdown(entry.raw, entry.gift.mdImages || {}) +
        "</div>";
      hideRedundantTitle(el, entry.gift, entry.raw);
    }
  }

  let scheduled = false;
  function scheduleScan() {
    if (scheduled) return;
    scheduled = true;
    requestAnimationFrame(() => {
      scheduled = false;
      try { scanAndUpgrade(); } catch (_) {}
    });
  }

  function startObserver() {
    scheduleScan();
    const mo = new MutationObserver(scheduleScan);
    mo.observe(document.body, {
      childList: true,
      subtree: true,
      characterData: true
    });
    window.addEventListener("storage", scheduleScan);
    document.addEventListener("click", () => setTimeout(scheduleScan, 40));
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", startObserver);
  } else {
    startObserver();
  }
})();
"""


# ---------------------------------------------------------------------------
# settings.html: Trình soạn thư Markdown gọn nhẹ, xem trước thời gian thực
# ---------------------------------------------------------------------------

SETTINGS_HTML_TEMPLATE = r"""<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Soạn thư Markdown • Hộp quà Giáng sinh</title>
  <link rel="stylesheet" href="assets/markdown-letter.css">
  <style>
    :root {
      --bg: #0c1019;
      --surface: #141a26;
      --surface-2: #1b2232;
      --border: rgba(255, 255, 255, 0.1);
      --border-strong: rgba(243, 196, 107, 0.35);
      --text: #f3f1ed;
      --muted: #9aa3b2;
      --accent: #f3c46b;
      --rose: #ff9ab5;
      --danger: #f06e7d;
      --radius: 14px;
    }

    * { box-sizing: border-box; }

    body {
      margin: 0;
      min-height: 100vh;
      font-family: "Be Vietnam Pro", "Inter", system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
      background:
        radial-gradient(900px 420px at 15% -10%, rgba(243, 196, 107, 0.08), transparent 60%),
        radial-gradient(760px 380px at 90% 0%, rgba(255, 154, 181, 0.07), transparent 55%),
        var(--bg);
      color: var(--text);
      padding: 0 0 36px;
    }

    .topbar {
      position: sticky;
      top: 0;
      z-index: 40;
      backdrop-filter: blur(14px);
      background: rgba(12, 16, 25, 0.85);
      border-bottom: 1px solid var(--border);
    }

    .topbar-inner {
      max-width: 1280px;
      margin: 0 auto;
      padding: 12px 20px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      flex-wrap: wrap;
    }

    .brand {
      display: flex;
      align-items: center;
      gap: 11px;
    }

    .brand-icon {
      width: 34px;
      height: 34px;
      border-radius: 10px;
      background: linear-gradient(135deg, rgba(243, 196, 107, 0.22), rgba(255, 154, 181, 0.22));
      border: 1px solid rgba(243, 196, 107, 0.3);
      display: grid;
      place-items: center;
      font-size: 17px;
    }

    .brand h1 {
      margin: 0;
      font-size: 15.5px;
      font-weight: 600;
      letter-spacing: -0.01em;
    }

    .brand p {
      margin: 2px 0 0;
      font-size: 12px;
      color: var(--muted);
    }

    .actions {
      display: flex;
      align-items: center;
      gap: 8px;
      flex-wrap: wrap;
    }

    .btn {
      appearance: none;
      border: 1px solid var(--border);
      background: var(--surface-2);
      color: var(--text);
      font: inherit;
      font-size: 13px;
      font-weight: 500;
      padding: 8px 13px;
      border-radius: 9px;
      cursor: pointer;
      display: inline-flex;
      align-items: center;
      gap: 6px;
      transition: background 0.16s ease, border-color 0.16s ease, transform 0.1s ease;
      text-decoration: none;
    }

    .btn:hover {
      background: #232c40;
      border-color: rgba(255, 255, 255, 0.2);
    }

    .btn:active { transform: translateY(1px); }

    .btn-primary {
      background: linear-gradient(135deg, #f3c46b, #e79e54);
      color: #1c150e;
      border-color: transparent;
      font-weight: 600;
    }

    .btn-primary:hover {
      background: linear-gradient(135deg, #f8cf81, #eeaa64);
      border-color: transparent;
    }

    .btn-ghost {
      background: transparent;
      border-color: var(--border);
      color: var(--muted);
    }

    .btn-ghost:hover { color: var(--text); }

    .container {
      max-width: 1280px;
      margin: 20px auto 0;
      padding: 0 20px;
    }

    /* Tabs hộp quà */
    .tabs-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      flex-wrap: wrap;
      margin-bottom: 14px;
    }

    .tabs {
      display: flex;
      gap: 8px;
      flex-wrap: wrap;
    }

    .tab-btn {
      border: 1px solid var(--border);
      background: var(--surface);
      color: var(--muted);
      font: inherit;
      font-size: 13.5px;
      font-weight: 500;
      padding: 8px 15px;
      border-radius: 999px;
      cursor: pointer;
      display: inline-flex;
      align-items: center;
      gap: 8px;
      transition: all 0.18s ease;
    }

    .tab-btn:hover {
      color: var(--text);
      border-color: rgba(255, 255, 255, 0.22);
    }

    .tab-btn.active {
      color: var(--text);
      background: var(--surface-2);
      border-color: var(--border-strong);
      box-shadow: 0 0 0 1px rgba(243, 196, 107, 0.12);
    }

    .dot {
      width: 10px;
      height: 10px;
      border-radius: 50%;
      flex-shrink: 0;
    }

    .mobile-mode {
      display: none;
      gap: 4px;
      background: var(--surface);
      border: 1px solid var(--border);
      padding: 3px;
      border-radius: 10px;
    }

    .mobile-mode button {
      border: 0;
      background: transparent;
      color: var(--muted);
      font: inherit;
      font-size: 12.5px;
      padding: 5px 12px;
      border-radius: 7px;
      cursor: pointer;
    }

    .mobile-mode button.active {
      background: var(--surface-2);
      color: var(--text);
    }

    /* Thanh thông tin tùy chọn gọn nhẹ */
    .meta-bar {
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: var(--radius);
      padding: 12px 15px;
      display: grid;
      grid-template-columns: minmax(180px, 240px) 1fr auto;
      gap: 12px;
      align-items: center;
      margin-bottom: 14px;
    }

    .field-inline label {
      display: block;
      font-size: 11px;
      color: var(--muted);
      margin-bottom: 4px;
      letter-spacing: 0.02em;
    }

    .input {
      width: 100%;
      background: var(--bg);
      color: var(--text);
      border: 1px solid var(--border);
      border-radius: 8px;
      padding: 7px 10px;
      font: inherit;
      font-size: 13px;
      outline: none;
      transition: border-color 0.16s ease;
    }

    .input:focus { border-color: var(--border-strong); }

    .cover-controls {
      display: flex;
      align-items: center;
      gap: 8px;
      flex-wrap: wrap;
    }

    .cover-thumb {
      width: 38px;
      height: 38px;
      border-radius: 8px;
      object-fit: cover;
      border: 1px solid var(--border);
      flex-shrink: 0;
      display: none;
    }

    .cover-thumb.show { display: block; }

    /* Khu vực soạn thảo & xem trước */
    .workspace {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 16px;
      align-items: stretch;
    }

    .panel {
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: var(--radius);
      display: flex;
      flex-direction: column;
      overflow: hidden;
      min-height: 540px;
    }

    .panel-head {
      padding: 9px 12px;
      border-bottom: 1px solid var(--border);
      background: rgba(255, 255, 255, 0.02);
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      flex-wrap: wrap;
    }

    .toolbar {
      display: flex;
      align-items: center;
      gap: 3px;
      flex-wrap: wrap;
    }

    .tb-btn {
      border: 1px solid transparent;
      background: transparent;
      color: var(--muted);
      font: inherit;
      font-size: 12.5px;
      font-weight: 600;
      min-width: 28px;
      height: 28px;
      padding: 0 7px;
      border-radius: 6px;
      cursor: pointer;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      transition: all 0.14s ease;
    }

    .tb-btn:hover {
      background: var(--surface-2);
      color: var(--text);
      border-color: var(--border);
    }

    .tb-sep {
      width: 1px;
      height: 16px;
      background: var(--border);
      margin: 0 4px;
    }

    .editor-area {
      flex: 1;
      width: 100%;
      border: 0;
      outline: none;
      resize: vertical;
      background: transparent;
      color: var(--text);
      font-family: "JetBrains Mono", "Fira Code", "SFMono-Regular", Consolas, monospace;
      font-size: 14px;
      line-height: 1.72;
      padding: 18px 20px;
      min-height: 440px;
    }

    .editor-area::placeholder {
      color: rgba(154, 163, 178, 0.48);
    }

    .panel-foot {
      padding: 8px 14px;
      border-top: 1px solid var(--border);
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      font-size: 11.5px;
      color: var(--muted);
      flex-wrap: wrap;
    }

    /* Xem trước */
    .preview-label {
      font-size: 12px;
      font-weight: 600;
      color: var(--muted);
      letter-spacing: 0.03em;
      text-transform: uppercase;
    }

    .preview-wrap {
      flex: 1;
      padding: 20px;
      overflow-y: auto;
      background:
        radial-gradient(480px 260px at 50% 0%, rgba(243, 196, 107, 0.06), transparent 70%),
        #0f1420;
    }

    .preview-wrap.theme-light {
      background: #efe6dc;
    }

    .preview-card {
      max-width: 560px;
      margin: 0 auto;
      border-radius: 18px;
      padding: 26px 28px;
      background: rgba(20, 26, 39, 0.92);
      border: 1px solid rgba(243, 196, 107, 0.2);
      box-shadow: 0 18px 46px rgba(0, 0, 0, 0.34);
    }

    .preview-wrap.theme-light .preview-card {
      background: #fffaf3;
      border-color: rgba(135, 86, 74, 0.18);
      box-shadow: 0 14px 38px rgba(84, 52, 34, 0.14);
    }

    .preview-pill {
      display: inline-block;
      font-size: 11.5px;
      font-weight: 600;
      letter-spacing: 0.06em;
      text-transform: uppercase;
      color: var(--accent);
      margin-bottom: 12px;
      padding: 3px 10px;
      border-radius: 999px;
      background: rgba(243, 196, 107, 0.12);
      border: 1px solid rgba(243, 196, 107, 0.25);
    }

    .preview-wrap.theme-light .preview-pill {
      color: #a14b31;
      background: rgba(199, 74, 111, 0.08);
      border-color: rgba(199, 74, 111, 0.22);
    }

    .preview-cover {
      margin: 0 0 18px;
      text-align: center;
    }

    .preview-cover img {
      max-width: 100%;
      max-height: 280px;
      border-radius: 12px;
      display: block;
      margin: 0 auto;
      border: 1px solid rgba(255, 255, 255, 0.1);
    }

    .preview-cover figcaption {
      margin-top: 6px;
      font-size: 12.5px;
      font-style: italic;
      color: var(--muted);
    }

    .preview-wrap.theme-light .preview-cover figcaption {
      color: #7c6860;
    }

    .empty-hint {
      text-align: center;
      color: var(--muted);
      font-size: 13.5px;
      padding: 40px 12px;
      font-style: italic;
    }

    /* Hộp cú pháp gọn nhẹ */
    .cheatsheet {
      display: none;
      margin-top: 10px;
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: var(--radius);
      padding: 12px 16px;
      font-size: 12.5px;
      color: var(--muted);
    }

    .cheatsheet.open { display: block; }

    .cs-grid {
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
      gap: 6px 16px;
    }

    .cs-grid code {
      color: var(--accent);
      font-family: "JetBrains Mono", Consolas, monospace;
      font-size: 12px;
      background: rgba(243, 196, 107, 0.08);
      padding: 1px 5px;
      border-radius: 4px;
    }

    /* Modal Cài đặt chung */
    .modal-backdrop {
      position: fixed;
      inset: 0;
      z-index: 90;
      background: rgba(6, 9, 15, 0.72);
      backdrop-filter: blur(6px);
      display: none;
      align-items: center;
      justify-content: center;
      padding: 16px;
    }

    .modal-backdrop.open { display: flex; }

    .modal-box {
      width: 100%;
      max-width: 520px;
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 16px;
      padding: 20px 22px;
      box-shadow: 0 24px 60px rgba(0, 0, 0, 0.5);
    }

    .modal-box h2 {
      margin: 0 0 6px;
      font-size: 17px;
    }

    .modal-box .sub {
      margin: 0 0 16px;
      font-size: 12.5px;
      color: var(--muted);
      line-height: 1.5;
    }

    .modal-field {
      margin-bottom: 12px;
    }

    .modal-field label {
      display: block;
      font-size: 12px;
      color: var(--muted);
      margin-bottom: 4px;
    }

    .modal-actions {
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 8px;
      margin-top: 18px;
      flex-wrap: wrap;
    }

    .toast {
      position: fixed;
      bottom: 22px;
      left: 50%;
      transform: translateX(-50%) translateY(16px);
      background: #1f2738;
      color: var(--text);
      border: 1px solid var(--border-strong);
      padding: 10px 16px;
      border-radius: 999px;
      font-size: 13px;
      box-shadow: 0 12px 30px rgba(0, 0, 0, 0.4);
      opacity: 0;
      pointer-events: none;
      transition: all 0.22s ease;
      z-index: 120;
    }

    .toast.show {
      opacity: 1;
      transform: translateX(-50%) translateY(0);
    }

    .inline-assets-strip {
      display: none;
      gap: 6px;
      align-items: center;
      flex-wrap: wrap;
      padding: 6px 14px;
      border-top: 1px solid var(--border);
      background: rgba(255, 255, 255, 0.015);
      font-size: 11.5px;
      color: var(--muted);
    }

    .inline-assets-strip.show { display: flex; }

    .asset-chip {
      display: inline-flex;
      align-items: center;
      gap: 5px;
      background: var(--surface-2);
      border: 1px solid var(--border);
      padding: 2px 7px 2px 4px;
      border-radius: 999px;
      color: var(--text);
      font-family: "JetBrains Mono", Consolas, monospace;
      font-size: 11px;
    }

    .asset-chip img {
      width: 18px;
      height: 18px;
      border-radius: 50%;
      object-fit: cover;
    }

    .asset-chip button {
      border: 0;
      background: transparent;
      color: var(--muted);
      cursor: pointer;
      padding: 0 2px;
      font-size: 12px;
    }

    .asset-chip button:hover { color: var(--danger); }

    @media (max-width: 960px) {
      .meta-bar { grid-template-columns: 1fr; }
      .workspace { grid-template-columns: 1fr; }
      .mobile-mode { display: inline-flex; }
      .workspace[data-view="edit"] .preview-panel { display: none; }
      .workspace[data-view="preview"] .editor-panel { display: none; }
    }
  </style>
</head>
<body>
  <header class="topbar">
    <div class="topbar-inner">
      <div class="brand">
        <div class="brand-icon">&#127873;</div>
        <div>
          <h1>Soạn thư Markdown</h1>
          <p>Không bắt buộc tiêu đề • tự do gõ chữ to, cách dòng, chèn ảnh</p>
        </div>
      </div>
      <div class="actions">
        <button class="btn btn-ghost" id="btnGeneral" type="button">Cài đặt chung</button>
        <a class="btn" id="btnOpenSite" href="index.html" target="_blank" rel="noopener">Xem thử</a>
        <button class="btn" id="btnExport" type="button">Xuất gifts_config.js</button>
        <button class="btn btn-primary" id="btnSave" type="button">Lưu thay đổi</button>
      </div>
    </div>
  </header>

  <main class="container">
    <div class="tabs-row">
      <div class="tabs" id="giftTabs"></div>
      <div class="mobile-mode" id="mobileMode">
        <button type="button" data-mode="edit" class="active">Soạn</button>
        <button type="button" data-mode="preview">Xem trước</button>
      </div>
    </div>

    <section class="meta-bar">
      <div class="field-inline">
        <label for="inputLabel">Nhãn hộp quà (tùy chọn — có thể bỏ trống)</label>
        <input id="inputLabel" class="input" type="text" placeholder="Để trống nếu không cần">
      </div>
      <div class="field-inline">
        <label for="inputImage">Ảnh đầu thư (tùy chọn — dán link hoặc chọn file)</label>
        <div class="cover-controls">
          <img id="coverThumb" class="cover-thumb" alt="">
          <input id="inputImage" class="input" style="flex:1; min-width:150px;" type="text" placeholder="assets/images/... hoặc https://...">
          <input id="inputCaption" class="input" style="flex:0.75; min-width:120px;" type="text" placeholder="Chú thích ảnh (tùy chọn)">
        </div>
      </div>
      <div class="cover-controls" style="padding-top:16px;">
        <button class="btn" id="btnUploadCover" type="button">Chọn ảnh</button>
        <button class="btn btn-ghost" id="btnClearCover" type="button" title="Xóa ảnh đầu thư">Xóa</button>
        <input id="fileCover" type="file" accept="image/*" hidden>
        <input id="fileInlineImg" type="file" accept="image/*" hidden>
      </div>
    </section>

    <section class="workspace" id="workspace" data-view="edit">
      <div class="panel editor-panel">
        <div class="panel-head">
          <div class="toolbar" id="toolbar">
            <button class="tb-btn" type="button" data-action="h1" title="Tiêu đề lớn (#)">H1</button>
            <button class="tb-btn" type="button" data-action="h2" title="Tiêu đề vừa (##)">H2</button>
            <button class="tb-btn" type="button" data-action="h3" title="Tiêu đề nhỏ (###)">H3</button>
            <span class="tb-sep"></span>
            <button class="tb-btn" type="button" data-action="bold" title="In đậm"><strong>B</strong></button>
            <button class="tb-btn" type="button" data-action="italic" title="In nghiêng"><em>I</em></button>
            <button class="tb-btn" type="button" data-action="strike" title="Gạch ngang"><del>S</del></button>
            <button class="tb-btn" type="button" data-action="mark" title="Đánh dấu sáng">==</button>
            <span class="tb-sep"></span>
            <button class="tb-btn" type="button" data-action="quote" title="Trích dẫn">&#10077;</button>
            <button class="tb-btn" type="button" data-action="list" title="Danh sách gạch đầu dòng">&bull;</button>
            <button class="tb-btn" type="button" data-action="olist" title="Danh sách đánh số">1.</button>
            <button class="tb-btn" type="button" data-action="hr" title="Đường kẻ ngang">&mdash;</button>
            <button class="tb-btn" type="button" data-action="center" title="Căn giữa khối chữ">&#8801;</button>
            <span class="tb-sep"></span>
            <button class="tb-btn" type="button" data-action="link" title="Chèn liên kết">Link</button>
            <button class="tb-btn" type="button" data-action="img" title="Chèn ảnh ngay trong thư">Ảnh</button>
          </div>
          <button class="tb-btn" id="btnToggleHelp" type="button" title="Xem nhanh cú pháp Markdown">? Cú pháp</button>
        </div>

        <textarea
          id="mdEditor"
          class="editor-area"
          spellcheck="false"
          placeholder="Gõ nội dung thư ở đây theo kiểu Markdown...&#10;&#10;# Ví dụ tiêu đề lớn (không bắt buộc)&#10;&#10;Chữ **in đậm**, *in nghiêng*, ==làm nổi bật==.&#10;Nhấn Enter 1 lần để xuống dòng, Enter nhiều lần để cách rộng hơn.&#10;&#10;> Một câu trích dẫn nho nhỏ&#10;&#10;---&#10;&#10;:::center&#10;Merry Christmas&#10;:::"
        ></textarea>

        <div class="inline-assets-strip" id="inlineAssets"></div>

        <div class="panel-foot">
          <span id="statsText">0 từ • 0 ký tự</span>
          <span>Enter 1 lần: xuống dòng • Enter nhiều lần: giữ nguyên khoảng cách</span>
        </div>
      </div>

      <div class="panel preview-panel">
        <div class="panel-head">
          <span class="preview-label">Xem trước lá thư</span>
          <div style="display:flex; gap:6px; align-items:center;">
            <button class="tb-btn" id="btnToggleTheme" type="button">Nền tối</button>
          </div>
        </div>
        <div class="preview-wrap" id="previewWrap">
          <article class="preview-card">
            <div class="preview-pill" id="previewPill" style="display:none;"></div>
            <figure class="preview-cover" id="previewCover" style="display:none;">
              <img id="previewCoverImg" alt="">
              <figcaption id="previewCoverCap"></figcaption>
            </figure>
            <div id="previewContent"></div>
          </article>
        </div>
      </div>
    </section>

    <div class="cheatsheet" id="cheatsheet">
      <div class="cs-grid">
        <div><code># Chữ lớn</code> Tiêu đề lớn nhất</div>
        <div><code>## Chữ vừa</code> Tiêu đề cấp 2</div>
        <div><code>### Chữ nhỏ</code> Tiêu đề cấp 3</div>
        <div><code>**đậm**</code> &nbsp; <code>*nghiêng*</code></div>
        <div><code>~~gạch~~</code> &nbsp; <code>==highlight==</code></div>
        <div><code>&gt; câu trích</code> Khung trích dẫn</div>
        <div><code>- mục</code> hoặc <code>1. mục</code> Danh sách</div>
        <div><code>---</code> Đường kẻ trang trí</div>
        <div><code>[tên](https://...)</code> Liên kết</div>
        <div><code>![mô tả](link)</code> Ảnh trong thư</div>
        <div><code>:::center ... :::</code> Căn giữa</div>
        <div><code>:::right ... :::</code> Căn phải</div>
      </div>
    </div>
  </main>

  <div class="modal-backdrop" id="generalModal">
    <div class="modal-box">
      <h2>Cài đặt chung &amp; sao lưu</h2>
      <p class="sub">
        Chạy <code>python start_web.py</code> để <strong>settings.html</strong> đồng bộ trực tiếp với <strong>index.html</strong>.
        Trước khi gửi hoặc tải thư mục lên web, hãy bấm <strong>Xuất gifts_config.js</strong> và chép đè vào <code>data/gifts_config.js</code>.
      </p>
      <div id="extraFields"></div>
      <div class="modal-actions">
        <div style="display:flex; gap:8px; flex-wrap:wrap;">
          <button class="btn" id="btnImport" type="button">Nhập backup</button>
          <button class="btn btn-ghost" id="btnReset" type="button" style="color:var(--danger);">Khôi phục gốc</button>
          <input id="fileImport" type="file" accept=".js,.json,application/json,text/javascript" hidden>
        </div>
        <button class="btn btn-primary" id="btnCloseGeneral" type="button">Đóng</button>
      </div>
    </div>
  </div>

  <div class="toast" id="toast"></div>

  <script src="data/gifts_config.js"></script>
  <script>
    /*__GIFT_MD_BOOTSTRAP__*/
  </script>
  <script src="assets/markdown-letter.js"></script>
  <script>
    (function () {
      "use strict";

      const META = window.__GIFT_MD_META__ || {
        storageKey: "christmas_gift_config_v1",
        globalVar: "GIFTS_CONFIG",
        giftsKey: "gifts",
        bodyKey: "content",
        titleKey: "title",
        labelKey: "label",
        imageKey: "image",
        captionKey: "caption",
        colorKey: "color",
        isRootArray: false
      };
      const DEFAULTS = window.__GIFT_MD_DEFAULTS__ || { gifts: [] };

      const FALLBACK_COLORS = ["#f3c46b", "#fa3857", "#21b48b", "#9cbfff"];
      let config = loadInitialConfig();
      let activeIdx = 0;
      let previewTheme = "dark";
      let toastTimer = null;

      function clone(obj) {
        return JSON.parse(JSON.stringify(obj));
      }

      function getGiftsArray(cfg) {
        if (META.isRootArray) return Array.isArray(cfg) ? cfg : [];
        const key = META.giftsKey || "gifts";
        if (!Array.isArray(cfg[key])) cfg[key] = [];
        return cfg[key];
      }

      function loadInitialConfig() {
        try {
          const saved = localStorage.getItem(META.storageKey);
          if (saved) {
            const parsed = JSON.parse(saved);
            if (parsed && (Array.isArray(parsed) || typeof parsed === "object")) {
              return parsed;
            }
          }
        } catch (_) {}

        const fromFile = META.globalVar && window[META.globalVar];
        if (fromFile && (Array.isArray(fromFile) || typeof fromFile === "object")) {
          return clone(fromFile);
        }
        return clone(DEFAULTS);
      }

      function getGiftBody(g) {
        if (typeof g.markdown === "string") return g.markdown;
        if (META.bodyKey && typeof g[META.bodyKey] === "string") return g[META.bodyKey];
        return "";
      }

      function setGiftBody(g, val) {
        g.markdown = val;
        if (META.bodyKey) g[META.bodyKey] = val;
        g.mdHideTitle = true;
        if (META.titleKey) g[META.titleKey] = "";
      }

      function getGiftField(g, key, fallback) {
        return key && typeof g[key] === "string" ? g[key] : (fallback || "");
      }

      function setGiftField(g, key, val) {
        if (key) g[key] = val;
      }

      function showToast(msg) {
        const el = document.getElementById("toast");
        el.textContent = msg;
        el.classList.add("show");
        clearTimeout(toastTimer);
        toastTimer = setTimeout(() => el.classList.remove("show"), 2600);
      }

      function renderTabs() {
        const gifts = getGiftsArray(config);
        const container = document.getElementById("giftTabs");
        container.innerHTML = "";
        gifts.forEach((g, idx) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = "tab-btn" + (idx === activeIdx ? " active" : "");
          const color = getGiftField(g, META.colorKey) || FALLBACK_COLORS[idx % FALLBACK_COLORS.length];
          const label = getGiftField(g, META.labelKey).trim() || ("Hộp quà " + (idx + 1));
          const dot = document.createElement("span");
          dot.className = "dot";
          dot.style.background = color;
          btn.appendChild(dot);
          btn.appendChild(document.createTextNode(label));
          btn.addEventListener("click", () => {
            activeIdx = idx;
            syncFormFromActive();
            renderTabs();
          });
          container.appendChild(btn);
        });
      }

      function syncFormFromActive() {
        const gifts = getGiftsArray(config);
        const g = gifts[activeIdx];
        if (!g) return;
        document.getElementById("inputLabel").value = getGiftField(g, META.labelKey);
        document.getElementById("inputImage").value = getGiftField(g, META.imageKey);
        document.getElementById("inputCaption").value = getGiftField(g, META.captionKey);
        document.getElementById("mdEditor").value = getGiftBody(g);
        renderCoverThumb();
        renderInlineAssets();
        renderPreview();
      }

      function renderCoverThumb() {
        const gifts = getGiftsArray(config);
        const g = gifts[activeIdx];
        const src = getGiftField(g, META.imageKey).trim();
        const thumb = document.getElementById("coverThumb");
        if (src) {
          thumb.src = src;
          thumb.classList.add("show");
        } else {
          thumb.removeAttribute("src");
          thumb.classList.remove("show");
        }
      }

      function renderInlineAssets() {
        const gifts = getGiftsArray(config);
        const g = gifts[activeIdx];
        const strip = document.getElementById("inlineAssets");
        const map = g && g.mdImages && typeof g.mdImages === "object" ? g.mdImages : {};
        const keys = Object.keys(map);
        if (!keys.length) {
          strip.classList.remove("show");
          strip.innerHTML = "";
          return;
        }
        strip.classList.add("show");
        strip.innerHTML = "<span>Ảnh trong thư:</span>";
        keys.forEach((k) => {
          const chip = document.createElement("span");
          chip.className = "asset-chip";
          const img = document.createElement("img");
          img.src = map[k];
          chip.appendChild(img);
          chip.appendChild(document.createTextNode("@" + k));
          const del = document.createElement("button");
          del.type = "button";
          del.textContent = "×";
          del.title = "Xóa ảnh @" + k;
          del.addEventListener("click", () => {
            delete g.mdImages[k];
            const re = new RegExp("\\n?!\\[[^\\]]*\\]\\(@" + k + "\\)\\n?", "g");
            const ed = document.getElementById("mdEditor");
            ed.value = ed.value.replace(re, "\n");
            setGiftBody(g, ed.value);
            renderInlineAssets();
            renderPreview();
          });
          chip.appendChild(del);
          strip.appendChild(chip);
        });
      }

      function renderPreview() {
        const gifts = getGiftsArray(config);
        const g = gifts[activeIdx];
        if (!g) return;
        const body = document.getElementById("mdEditor").value;
        const label = getGiftField(g, META.labelKey).trim();
        const imgUrl = getGiftField(g, META.imageKey).trim();
        const cap = getGiftField(g, META.captionKey).trim();

        const pill = document.getElementById("previewPill");
        if (label) {
          pill.textContent = label;
          pill.style.display = "inline-block";
        } else {
          pill.style.display = "none";
        }

        const cover = document.getElementById("previewCover");
        const coverImg = document.getElementById("previewCoverImg");
        const coverCap = document.getElementById("previewCoverCap");
        if (imgUrl) {
          coverImg.src = imgUrl;
          coverCap.textContent = cap;
          coverCap.style.display = cap ? "block" : "none";
          cover.style.display = "block";
        } else {
          cover.style.display = "none";
        }

        const content = document.getElementById("previewContent");
        if (!body.trim()) {
          content.innerHTML = '<div class="empty-hint">Nội dung thư đang trống — bắt đầu gõ ở khung bên trái nhé.</div>';
        } else if (window.GiftMarkdown) {
          window.GiftMarkdown.renderInto(content, body, g.mdImages || {}, previewTheme);
        }

        const words = body.trim() ? body.trim().split(/\s+/).length : 0;
        document.getElementById("statsText").textContent = words + " từ • " + body.length + " ký tự";
      }

      function compressImage(file, maxSide, quality) {
        return new Promise((resolve, reject) => {
          const reader = new FileReader();
          reader.onerror = () => reject(new Error("Không đọc được file ảnh."));
          reader.onload = () => {
            const img = new Image();
            img.onerror = () => reject(new Error("File ảnh không hợp lệ."));
            img.onload = () => {
              let { width, height } = img;
              if (width > maxSide || height > maxSide) {
                if (width >= height) {
                  height = Math.round((height * maxSide) / width);
                  width = maxSide;
                } else {
                  width = Math.round((width * maxSide) / height);
                  height = maxSide;
                }
              }
              const canvas = document.createElement("canvas");
              canvas.width = width;
              canvas.height = height;
              const ctx = canvas.getContext("2d");
              ctx.drawImage(img, 0, 0, width, height);
              const out = canvas.toDataURL("image/jpeg", quality);
              resolve(out);
            };
            img.src = reader.result;
          };
          reader.readAsDataURL(file);
        });
      }

      function insertAtCursor(before, after, placeholder) {
        const ed = document.getElementById("mdEditor");
        const start = ed.selectionStart;
        const end = ed.selectionEnd;
        const selected = ed.value.slice(start, end) || placeholder || "";
        const replacement = before + selected + after;
        ed.focus();
        ed.setRangeText(replacement, start, end, "select");
        if (!ed.value.slice(start, end) || selected === placeholder) {
          ed.setSelectionRange(start + before.length, start + before.length + selected.length);
        }
        const g = getGiftsArray(config)[activeIdx];
        if (g) setGiftBody(g, ed.value);
        renderPreview();
      }

      function applyLinePrefix(prefix) {
        const ed = document.getElementById("mdEditor");
        const start = ed.selectionStart;
        const lineStart = ed.value.lastIndexOf("\n", start - 1) + 1;
        const end = ed.selectionEnd;
        const slice = ed.value.slice(lineStart, end);
        const updated = slice.split("\n").map((l) => prefix + l).join("\n");
        ed.focus();
        ed.setRangeText(updated, lineStart, end, "end");
        const g = getGiftsArray(config)[activeIdx];
        if (g) setGiftBody(g, ed.value);
        renderPreview();
      }

      function saveConfig() {
        try {
          localStorage.setItem(META.storageKey, JSON.stringify(config));
          showToast("Đã lưu thay đổi! Mở Xem thử để kiểm tra.");
        } catch (err) {
          showToast("Không lưu được (bộ nhớ trình duyệt đầy). Hãy giảm ảnh hoặc xuất gifts_config.js.");
        }
      }

      function exportConfigJs() {
        const varName = META.globalVar || "GIFTS_CONFIG";
        const header = "/* Tự động xuất từ settings.html (chế độ Markdown) */\n";
        const content = header + "window." + varName + " = " + JSON.stringify(config, null, 2) + ";\n";
        const blob = new Blob([content], { type: "text/javascript;charset=utf-8" });
        const url = URL.createObjectURL(blob);
        const a = document.createElement("a");
        a.href = url;
        a.download = "gifts_config.js";
        document.body.appendChild(a);
        a.click();
        a.remove();
        URL.revokeObjectURL(url);
        showToast("Đã tải gifts_config.js — chép đè vào data/gifts_config.js nhé!");
      }

      function parseImportedText(text) {
        const trimmed = text.trim();
        if (trimmed.startsWith("{") || trimmed.startsWith("[")) {
          return JSON.parse(trimmed);
        }
        const m = /(?:window\.\w+|(?:const|let|var)\s+\w+)\s*=\s*([\[{][\s\S]*[\]}])\s*;?\s*$/.exec(trimmed);
        if (m) return JSON.parse(m[1]);
        throw new Error("Không nhận dạng được định dạng backup.");
      }

      function buildExtraFields() {
        const wrap = document.getElementById("extraFields");
        wrap.innerHTML = "";
        if (META.isRootArray) return;
        const giftsKey = META.giftsKey || "gifts";
        const keys = Object.keys(config).filter((k) => k !== giftsKey && typeof config[k] === "string");
        if (!keys.length) {
          const p = document.createElement("p");
          p.className = "sub";
          p.style.marginBottom = "0";
          p.textContent = "Không có trường thông tin phụ nào ngoài 3 hộp quà.";
          wrap.appendChild(p);
          return;
        }
        keys.forEach((k) => {
          const row = document.createElement("div");
          row.className = "modal-field";
          const lbl = document.createElement("label");
          lbl.textContent = k;
          const inp = document.createElement("input");
          inp.className = "input";
          inp.value = config[k];
          inp.addEventListener("input", () => { config[k] = inp.value; });
          row.appendChild(lbl);
          row.appendChild(inp);
          wrap.appendChild(row);
        });
      }

      // Gắn sự kiện
      document.getElementById("inputLabel").addEventListener("input", (e) => {
        const g = getGiftsArray(config)[activeIdx];
        if (!g) return;
        setGiftField(g, META.labelKey, e.target.value);
        renderTabs();
        renderPreview();
      });

      document.getElementById("inputImage").addEventListener("input", (e) => {
        const g = getGiftsArray(config)[activeIdx];
        if (!g) return;
        setGiftField(g, META.imageKey, e.target.value.trim());
        renderCoverThumb();
        renderPreview();
      });

      document.getElementById("inputCaption").addEventListener("input", (e) => {
        const g = getGiftsArray(config)[activeIdx];
        if (!g) return;
        setGiftField(g, META.captionKey, e.target.value);
        renderPreview();
      });

      document.getElementById("mdEditor").addEventListener("input", (e) => {
        const g = getGiftsArray(config)[activeIdx];
        if (!g) return;
        setGiftBody(g, e.target.value);
        renderPreview();
      });

      document.getElementById("btnUploadCover").addEventListener("click", () => {
        document.getElementById("fileCover").click();
      });

      document.getElementById("fileCover").addEventListener("change", async (e) => {
        const file = e.target.files[0];
        if (!file) return;
        try {
          const dataUrl = await compressImage(file, 960, 0.82);
          const g = getGiftsArray(config)[activeIdx];
          setGiftField(g, META.imageKey, dataUrl);
          document.getElementById("inputImage").value = dataUrl;
          renderCoverThumb();
          renderPreview();
          showToast("Đã chọn và nén ảnh đầu thư.");
        } catch (err) {
          showToast(err.message);
        }
        e.target.value = "";
      });

      document.getElementById("btnClearCover").addEventListener("click", () => {
        const g = getGiftsArray(config)[activeIdx];
        if (!g) return;
        setGiftField(g, META.imageKey, "");
        setGiftField(g, META.captionKey, "");
        document.getElementById("inputImage").value = "";
        document.getElementById("inputCaption").value = "";
        renderCoverThumb();
        renderPreview();
      });

      document.getElementById("fileInlineImg").addEventListener("change", async (e) => {
        const file = e.target.files[0];
        if (!file) return;
        try {
          const dataUrl = await compressImage(file, 880, 0.8);
          const g = getGiftsArray(config)[activeIdx];
          if (!g.mdImages || typeof g.mdImages !== "object") g.mdImages = {};
          let idx = 1;
          while (g.mdImages["anh" + idx]) idx++;
          const key = "anh" + idx;
          g.mdImages[key] = dataUrl;
          insertAtCursor("\n![", "](@" + key + ")\n", "Chú thích ảnh");
          renderInlineAssets();
          showToast("Đã chèn @" + key + " vào giữa thư.");
        } catch (err) {
          showToast(err.message);
        }
        e.target.value = "";
      });

      document.getElementById("toolbar").addEventListener("click", (e) => {
        const btn = e.target.closest("button[data-action]");
        if (!btn) return;
        const act = btn.dataset.action;
        if (act === "h1") applyLinePrefix("# ");
        else if (act === "h2") applyLinePrefix("## ");
        else if (act === "h3") applyLinePrefix("### ");
        else if (act === "bold") insertAtCursor("**", "**", "chữ đậm");
        else if (act === "italic") insertAtCursor("*", "*", "chữ nghiêng");
        else if (act === "strike") insertAtCursor("~~", "~~", "gạch ngang");
        else if (act === "mark") insertAtCursor("==", "==", "điểm nhấn");
        else if (act === "quote") applyLinePrefix("> ");
        else if (act === "list") applyLinePrefix("- ");
        else if (act === "olist") applyLinePrefix("1. ");
        else if (act === "hr") insertAtCursor("\n---\n", "", "");
        else if (act === "center") insertAtCursor("\n:::center\n", "\n:::\n", "Nội dung căn giữa");
        else if (act === "link") insertAtCursor("[", "](https://)", "chữ hiển thị");
        else if (act === "img") document.getElementById("fileInlineImg").click();
      });

      document.getElementById("btnToggleHelp").addEventListener("click", () => {
        document.getElementById("cheatsheet").classList.toggle("open");
      });

      document.getElementById("btnToggleTheme").addEventListener("click", (e) => {
        previewTheme = previewTheme === "dark" ? "light" : "dark";
        const wrap = document.getElementById("previewWrap");
        wrap.classList.toggle("theme-light", previewTheme === "light");
        e.target.textContent = previewTheme === "dark" ? "Nền tối" : "Nền sáng";
        renderPreview();
      });

      document.getElementById("mobileMode").addEventListener("click", (e) => {
        const btn = e.target.closest("button[data-mode]");
        if (!btn) return;
        document.getElementById("workspace").dataset.view = btn.dataset.mode;
        Array.from(document.querySelectorAll("#mobileMode button")).forEach((b) =>
          b.classList.toggle("active", b === btn)
        );
      });

      document.getElementById("btnSave").addEventListener("click", saveConfig);
      document.getElementById("btnExport").addEventListener("click", exportConfigJs);

      document.getElementById("btnGeneral").addEventListener("click", () => {
        buildExtraFields();
        document.getElementById("generalModal").classList.add("open");
      });
      document.getElementById("btnCloseGeneral").addEventListener("click", () => {
        document.getElementById("generalModal").classList.remove("open");
      });
      document.getElementById("generalModal").addEventListener("click", (e) => {
        if (e.target.id === "generalModal") e.target.classList.remove("open");
      });

      document.getElementById("btnImport").addEventListener("click", () => {
        document.getElementById("fileImport").click();
      });
      document.getElementById("fileImport").addEventListener("change", (e) => {
        const file = e.target.files[0];
        if (!file) return;
        const reader = new FileReader();
        reader.onload = () => {
          try {
            config = parseImportedText(String(reader.result || ""));
            activeIdx = 0;
            renderTabs();
            syncFormFromActive();
            showToast("Đã nhập dữ liệu backup.");
          } catch (err) {
            showToast("Lỗi nhập file: " + err.message);
          }
        };
        reader.readAsText(file, "utf-8");
        e.target.value = "";
      });

      document.getElementById("btnReset").addEventListener("click", () => {
        if (!confirm("Khôi phục lại nội dung gốc lúc vừa nâng cấp?")) return;
        config = clone(DEFAULTS);
        localStorage.removeItem(META.storageKey);
        activeIdx = 0;
        renderTabs();
        syncFormFromActive();
        document.getElementById("generalModal").classList.remove("open");
        showToast("Đã khôi phục nội dung gốc.");
      });

      document.addEventListener("keydown", (e) => {
        if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "s") {
          e.preventDefault();
          saveConfig();
        }
      });

      renderTabs();
      syncFormFromActive();
    })();
  </script>
</body>
</html>
"""


# ---------------------------------------------------------------------------
# Phân tích JS literal an toàn để đọc data/gifts_config.js
# ---------------------------------------------------------------------------

def _strip_js_comments(src: str) -> str:
    out: list[str] = []
    i = 0
    n = len(src)
    in_str: str | None = None
    while i < n:
        ch = src[i]
        if in_str:
            out.append(ch)
            if ch == "\\" and i + 1 < n:
                out.append(src[i + 1])
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
            continue
        if ch in ('"', "'", "`"):
            in_str = ch
            out.append(ch)
            i += 1
            continue
        if ch == "/" and i + 1 < n and src[i + 1] == "/":
            i += 2
            while i < n and src[i] != "\n":
                i += 1
            continue
        if ch == "/" and i + 1 < n and src[i + 1] == "*":
            i += 2
            while i + 1 < n and not (src[i] == "*" and src[i + 1] == "/"):
                i += 1
            i += 2
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def _extract_balanced_literal(src: str, start: int) -> str:
    opener = src[start]
    closer = "}" if opener == "{" else "]"
    depth = 0
    in_str: str | None = None
    i = start
    n = len(src)
    while i < n:
        ch = src[i]
        if in_str:
            if ch == "\\" and i + 1 < n:
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
            continue
        if ch in ('"', "'", "`"):
            in_str = ch
        elif ch == opener:
            depth += 1
        elif ch == closer:
            depth -= 1
            if depth == 0:
                return src[start : i + 1]
        i += 1
    raise ValueError("Không tìm thấy dấu đóng ngoặc khớp trong gifts_config.js")


def _js_literal_to_json_fallback(literal: str) -> Any:
    """Chuyển đổi JS object literal sang JSON bằng Python thuần (dự phòng khi không có Node)."""
    cleaned = _strip_js_comments(literal)
    out: list[str] = []
    i = 0
    n = len(cleaned)
    while i < n:
        ch = cleaned[i]
        if ch in ('"', "'", "`"):
            quote = ch
            i += 1
            buf: list[str] = []
            while i < n:
                c = cleaned[i]
                if c == "\\" and i + 1 < n:
                    nxt = cleaned[i + 1]
                    if nxt == "\n":
                        i += 2
                        continue
                    if nxt == "'":
                        buf.append("'")
                    elif nxt == "`":
                        buf.append("`")
                    elif nxt == '"':
                        buf.append('\\"')
                    else:
                        buf.append("\\" + nxt)
                    i += 2
                    continue
                if c == quote:
                    i += 1
                    break
                if c == '"':
                    buf.append('\\"')
                elif c == "\n":
                    buf.append("\\n")
                elif c == "\r":
                    buf.append("\\r")
                elif c == "\t":
                    buf.append("\\t")
                else:
                    buf.append(c)
                i += 1
            out.append('"' + "".join(buf) + '"')
            continue
        # Nhận diện key chưa đặt trong dấu ngoặc kép (sau { hoặc ,)
        if ch.isalpha() or ch in ("_", "$"):
            start = i
            while i < n and (cleaned[i].isalnum() or cleaned[i] in ("_", "$")):
                i += 1
            word = cleaned[start:i]
            j = i
            while j < n and cleaned[j].isspace():
                j += 1
            if j < n and cleaned[j] == ":":
                # Kiểm tra ký tự có nghĩa trước đó là { hoặc ,
                prev = "".join(out).rstrip()
                if prev.endswith("{") or prev.endswith(","):
                    out.append(f'"{word}"')
                    continue
            if word == "undefined":
                out.append("null")
            else:
                out.append(word)
            continue
        out.append(ch)
        i += 1
    normalized = re.sub(r",\s*([}\]])", r"\1", "".join(out))
    return json.loads(normalized)


def parse_gifts_config(config_path: Path) -> tuple[str, Any, bool]:
    """Đọc data/gifts_config.js, trả về (tên biến toàn cục, dữ liệu Python, có dùng `window.`)."""
    text = config_path.read_text(encoding="utf-8")
    stripped = _strip_js_comments(text)
    assign_re = re.compile(
        r"(window\.([A-Za-z_$][\w$]*)|(?:const|let|var)\s+([A-Za-z_$][\w$]*))\s*=\s*([\[{])"
    )
    m = assign_re.search(stripped)
    if not m:
        raise ValueError(f"Không tìm thấy khai báo biến cấu hình trong {config_path}")
    uses_window = m.group(2) is not None
    var_name = m.group(2) or m.group(3)
    literal = _extract_balanced_literal(stripped, m.start(4))

    # Ưu tiên Node.js nếu có sẵn trên máy để phân tích JS chuẩn xác tuyệt đối
    node_bin = shutil.which("node")
    if node_bin:
        js_eval = (
            "const fs=require('fs'), vm=require('vm');"
            "const lit=fs.readFileSync(0,'utf8');"
            "const val=vm.runInNewContext('(' + lit + ')');"
            "process.stdout.write(JSON.stringify(val));"
        )
        proc = subprocess.run(
            [node_bin, "-e", js_eval],
            input=literal,
            text=True,
            encoding="utf-8",
            capture_output=True,
        )
        if proc.returncode == 0 and proc.stdout.strip():
            return var_name, json.loads(proc.stdout), uses_window

    return var_name, _js_literal_to_json_fallback(literal), uses_window


def detect_storage_key(index_html: str, settings_html: str) -> str:
    """Dò khóa localStorage thực tế mà index.html / settings.html đang dùng."""
    def collect_keys(html: str) -> list[str]:
        found: list[str] = []
        # 1. Hằng số dạng const STORAGE_KEY = 'abc';
        consts: dict[str, str] = {}
        for cm in re.finditer(
            r"""(?:const|let|var)\s+([A-Za-z_$][\w$]*)\s*=\s*(['"])([^'"\n]+)\2""",
            html,
        ):
            consts[cm.group(1)] = cm.group(3)
        # 2. localStorage.getItem('literal') hoặc getItem(CONST)
        for lm in re.finditer(
            r"""localStorage\.(?:getItem|setItem)\(\s*(?:(['"])([^'"\n]+)\1|([A-Za-z_$][\w$]*))""",
            html,
        ):
            if lm.group(2):
                found.append(lm.group(2))
            elif lm.group(3) and lm.group(3) in consts:
                found.append(consts[lm.group(3)])
        return found

    idx_keys = collect_keys(index_html)
    set_keys = collect_keys(settings_html)
    all_keys = idx_keys + [k for k in set_keys if k not in idx_keys]

    def score(k: str) -> tuple[int, int, int]:
        low = k.lower()
        noise = 1 if any(w in low for w in NOISE_STORAGE_WORDS) else 0
        shared = 1 if (k in idx_keys and k in set_keys) else 0
        relevant = sum(
            1 for w in ("gift", "config", "christmas", "letter", "card", "data", "box")
            if w in low
        )
        return (-noise, shared, relevant)

    if all_keys:
        best = max(all_keys, key=score)
        if not any(w in best.lower() for w in NOISE_STORAGE_WORDS):
            return best
    return "christmas_gift_config_v1"


def detect_schema(data: Any) -> dict[str, Any]:
    """Dò tên mảng quà và các khóa bên trong từng hộp quà."""
    is_root_array = isinstance(data, list)
    gifts_key: str | None = None
    gifts: list[dict[str, Any]] = []

    if is_root_array:
        gifts = [x for x in data if isinstance(x, dict)]
    elif isinstance(data, dict):
        for cand in GIFTS_KEY_CANDIDATES:
            val = data.get(cand)
            if isinstance(val, list) and val and isinstance(val[0], dict):
                gifts_key = cand
                gifts = val
                break
        if gifts_key is None:
            for k, val in data.items():
                if isinstance(val, list) and val and isinstance(val[0], dict):
                    gifts_key = k
                    gifts = val
                    break

    sample_keys: set[str] = set()
    for g in gifts:
        sample_keys.update(g.keys())

    def pick(candidates: tuple[str, ...], default: str) -> str:
        for c in candidates:
            if c in sample_keys:
                return c
        return default

    return {
        "isRootArray": is_root_array,
        "giftsKey": gifts_key or "gifts",
        "bodyKey": pick(BODY_KEY_CANDIDATES, "content"),
        "titleKey": pick(TITLE_KEY_CANDIDATES, "title"),
        "labelKey": pick(LABEL_KEY_CANDIDATES, "label"),
        "imageKey": pick(IMAGE_KEY_CANDIDATES, "image"),
        "captionKey": pick(CAPTION_KEY_CANDIDATES, "caption"),
        "colorKey": pick(COLOR_KEY_CANDIDATES, "color"),
    }


def migrate_gifts_to_markdown(
    data: Any, schema: dict[str, Any], merge_title: bool = True
) -> Any:
    """Chuyển title + body cũ thành trường markdown tự do, giữ nguyên ảnh và trường phụ."""
    import copy

    migrated = copy.deepcopy(data)
    gifts = migrated if schema["isRootArray"] else migrated.get(schema["giftsKey"], [])
    body_k = schema["bodyKey"]
    title_k = schema["titleKey"]

    for g in gifts:
        if not isinstance(g, dict):
            continue
        old_title = g.get(title_k, "") if isinstance(g.get(title_k), str) else ""
        old_body = ""
        if isinstance(g.get("markdown"), str):
            old_body = g["markdown"]
        elif isinstance(g.get(body_k), str):
            old_body = g[body_k]

        body_norm = old_body.replace("\r\n", "\n").replace("\r", "\n")
        title_clean = old_title.strip()

        if merge_title and title_clean:
            first_line = next((ln.strip() for ln in body_norm.split("\n") if ln.strip()), "")
            already_has_heading = first_line.startswith("#") and title_clean.lower() in first_line.lower()
            if not already_has_heading:
                body_norm = f"# {title_clean}\n\n{body_norm.lstrip()}" if body_norm.strip() else f"# {title_clean}"

        g["markdown"] = body_norm
        g[body_k] = body_norm
        g[title_k] = ""
        g["mdHideTitle"] = True
        if "mdImages" not in g or not isinstance(g["mdImages"], dict):
            g["mdImages"] = {}

    return migrated


def inject_into_index_html(html: str, meta: dict[str, Any]) -> str:
    """Gắn CSS/JS Markdown vào index.html theo marker rõ ràng (chạy lại không trùng lặp)."""
    css_block = (
        f"{MARKER_CSS_START}\n"
        '  <link rel="stylesheet" href="assets/markdown-letter.css">\n'
        f"  {MARKER_CSS_END}"
    )
    meta_json = json.dumps(meta, ensure_ascii=False)
    js_block = (
        f"{MARKER_JS_START}\n"
        f"  <script>window.__GIFT_MD_META__ = {meta_json};</script>\n"
        '  <script src="assets/markdown-letter.js"></script>\n'
        f"  {MARKER_JS_END}"
    )

    # Gỡ block cũ nếu chạy lại
    html = re.sub(
        re.escape(MARKER_CSS_START) + r"[\s\S]*?" + re.escape(MARKER_CSS_END),
        "",
        html,
    )
    html = re.sub(
        re.escape(MARKER_JS_START) + r"[\s\S]*?" + re.escape(MARKER_JS_END),
        "",
        html,
    )

    if re.search(r"</head>", html, flags=re.IGNORECASE):
        html = re.sub(r"</head>", f"  {css_block}\n</head>", html, count=1, flags=re.IGNORECASE)
    else:
        html = css_block + "\n" + html

    if re.search(r"</body>", html, flags=re.IGNORECASE):
        html = re.sub(r"</body>", f"  {js_block}\n</body>", html, count=1, flags=re.IGNORECASE)
    else:
        html = html + "\n" + js_block + "\n"

    return html


def build_settings_html(meta: dict[str, Any], defaults: Any) -> str:
    meta_json = json.dumps(meta, ensure_ascii=False).replace("</", "<\\/")
    defaults_json = json.dumps(defaults, ensure_ascii=False).replace("</", "<\\/")
    bootstrap = (
        f"window.__GIFT_MD_META__ = {meta_json};\n"
        f"    window.__GIFT_MD_DEFAULTS__ = {defaults_json};"
    )
    return SETTINGS_HTML_TEMPLATE.replace("/*__GIFT_MD_BOOTSTRAP__*/", bootstrap)


def write_gifts_config(path: Path, var_name: str, data: Any, uses_window: bool) -> None:
    prefix = f"window.{var_name}"
    header = "/* Đã nâng cấp sang chế độ thư Markdown (bởi upgrade_markdown.py) */\n"
    payload = json.dumps(data, ensure_ascii=False, indent=2)
    path.write_text(f"{header}{prefix} = {payload};\n", encoding="utf-8")


def find_target_dir(explicit: str | None) -> Path:
    if explicit:
        return Path(explicit).expanduser().resolve()
    cwd = Path.cwd()
    script_dir = Path(__file__).resolve().parent if "__file__" in globals() else cwd
    candidates = [
        cwd,
        cwd / "christmas_gift",
        script_dir / "christmas_gift",
        script_dir,
    ]
    for cand in candidates:
        if (cand / "index.html").is_file() and (cand / "data" / "gifts_config.js").is_file():
            return cand
    raise FileNotFoundError(
        "Không tìm thấy thư mục christmas_gift (cần có index.html và data/gifts_config.js). "
        "Hãy đặt script cạnh thư mục đó hoặc truyền --dir <đường-dẫn>."
    )


def backup_existing(target: Path) -> Path:
    stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    backup_dir = target / f"{BACKUP_PREFIX}{stamp}"
    idx = 2
    while backup_dir.exists():
        backup_dir = target / f"{BACKUP_PREFIX}{stamp}_{idx}"
        idx += 1
    backup_dir.mkdir(parents=True, exist_ok=True)
    for rel in ("index.html", "settings.html", "data/gifts_config.js"):
        src = target / rel
        if src.is_file():
            dst = backup_dir / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)
    return backup_dir


def restore_latest_backup(target: Path) -> None:
    backups = sorted(
        (p for p in target.iterdir() if p.is_dir() and p.name.startswith(BACKUP_PREFIX)),
        key=lambda p: p.name,
        reverse=True,
    )
    if not backups:
        raise FileNotFoundError(f"Chưa có bản sao lưu {BACKUP_PREFIX}* nào trong {target}")
    chosen = None
    for b in backups:
        idx_file = b / "index.html"
        if idx_file.is_file() and MARKER_JS_START not in idx_file.read_text(encoding="utf-8"):
            chosen = b
            break
    if chosen is None:
        chosen = backups[0]
    for rel in ("index.html", "settings.html", "data/gifts_config.js"):
        src = chosen / rel
        if src.is_file():
            dst = target / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)
    print(f"Đã khôi phục từ bản sao lưu: {chosen.name}")


def upgrade(target: Path, merge_title: bool, open_browser: bool) -> None:
    index_path = target / "index.html"
    settings_path = target / "settings.html"
    config_path = target / "data" / "gifts_config.js"
    assets_dir = target / "assets"
    assets_dir.mkdir(parents=True, exist_ok=True)

    index_html = index_path.read_text(encoding="utf-8")
    old_settings_html = settings_path.read_text(encoding="utf-8") if settings_path.is_file() else ""
    var_name, raw_data, uses_window = parse_gifts_config(config_path)
    storage_key = detect_storage_key(index_html, old_settings_html)
    schema = detect_schema(raw_data)

    backup_dir = backup_existing(target)

    migrated = migrate_gifts_to_markdown(raw_data, schema, merge_title=merge_title)

    meta = {
        "storageKey": storage_key,
        "globalVar": var_name,
        **schema,
    }

    (assets_dir / "markdown-letter.css").write_text(MARKDOWN_CSS, encoding="utf-8")
    (assets_dir / "markdown-letter.js").write_text(MARKDOWN_JS, encoding="utf-8")
    write_gifts_config(config_path, var_name, migrated, uses_window)
    settings_path.write_text(build_settings_html(meta, migrated), encoding="utf-8")
    index_path.write_text(inject_into_index_html(index_html, meta), encoding="utf-8")

    # Tóm tắt rõ ràng những gì đã dò và nâng cấp
    gifts = migrated if schema["isRootArray"] else migrated.get(schema["giftsKey"], [])
    print(f"Đã nâng cấp thành công thư mục: {target}")
    print(f"  - Bản sao lưu an toàn : {backup_dir.name}/")
    print(f"  - Biến cấu hình JS    : window.{var_name} ({len(gifts)} hộp quà)")
    print(f"  - Khóa localStorage   : {storage_key}")
    print(f"  - Trường nội dung cũ  : {schema['bodyKey']} (đã đồng bộ kèm 'markdown')")
    print(f"  - File đã tạo/cập nhật: assets/markdown-letter.css, assets/markdown-letter.js,")
    print("                          settings.html, data/gifts_config.js, index.html")
    print("\nBước tiếp theo:")
    print(f"  1. Vào {target.name}/ và chạy: python start_web.py")
    print("  2. Mở settings.html trên trình duyệt để soạn thư bằng Markdown (nhấn Ctrl+S để lưu).")
    print("  3. Khi ưng ý, bấm 'Xuất gifts_config.js' rồi chép đè vào data/gifts_config.js.")
    print("  (Nếu muốn quay lại bản cũ: chạy python upgrade_markdown.py --restore)")

    if open_browser:
        webbrowser.open(settings_path.as_uri())


def main() -> None:
    if hasattr(sys.stdout, "reconfigure"):
        try:
            sys.stdout.reconfigure(encoding="utf-8")
        except Exception:
            pass

    parser = argparse.ArgumentParser(
        description="Nâng cấp phần thư trong christmas_gift/ sang chế độ soạn Markdown tự do."
    )
    parser.add_argument("--dir", help="Đường dẫn tới thư mục christmas_gift/")
    parser.add_argument(
        "--no-merge-title",
        action="store_true",
        help="Không tự gộp tiêu đề cũ thành '# Tiêu đề' ở đầu nội dung.",
    )
    parser.add_argument(
        "--restore",
        action="store_true",
        help="Khôi phục index.html, settings.html và data/gifts_config.js từ bản sao lưu mới nhất.",
    )
    parser.add_argument(
        "--open",
        action="store_true",
        help="Tự mở settings.html sau khi nâng cấp xong.",
    )
    args = parser.parse_args()

    target = find_target_dir(args.dir)
    if args.restore:
        restore_latest_backup(target)
        return
    upgrade(target, merge_title=not args.no_merge_title, open_browser=args.open)


if __name__ == "__main__":
    main()
