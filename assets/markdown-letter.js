/* Trình kết xuất Markdown gọn nhẹ, chạy offline, an toàn XSS */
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
