/* ============================================================
   MDViewer Lite — in-page render logic
   Globals available (inlined before this file): marked, hljs, DOMPurify
   Swift calls window.__render(markdown, baseDir, preserve)
   ============================================================ */
(function () {
  "use strict";

  if (window.marked && marked.setOptions) {
    marked.setOptions({ gfm: true, breaks: false });
  }

  // slug for heading anchors (keeps unicode / Japanese letters)
  function slugify(s) {
    return (s || "")
      .toLowerCase()
      .trim()
      .replace(/[\s]+/g, "-")
      .replace(/[^\p{Letter}\p{Number}\-_]+/gu, "")
      .replace(/-{2,}/g, "-")
      .replace(/^-+|-+$/g, "") || "section";
  }

  // POSIX-style path join + normalise (base is an absolute dir)
  function joinPath(base, rel) {
    rel = rel.split("#")[0].split("?")[0];
    var parts = (base + "/" + rel).split("/");
    var out = [];
    for (var i = 0; i < parts.length; i++) {
      var p = parts[i];
      if (p === "" || p === ".") continue;
      if (p === "..") { out.pop(); continue; }
      out.push(p);
    }
    return "/" + out.join("/");
  }

  function toAbs(base, p) {
    if (/^file:/i.test(p)) return decodeURI(p.replace(/^file:\/\//i, ""));
    if (p.charAt(0) === "/") return p;
    return joinPath(base, p);
  }

  function decorate(content, baseDir) {
    // 1. heading ids (marked v12 no longer adds them)
    var used = {};
    content.querySelectorAll("h1,h2,h3,h4,h5,h6").forEach(function (h) {
      var id = h.id || slugify(h.textContent);
      var base = id, n = 1;
      while (used[id]) id = base + "-" + (n++);
      used[id] = true;
      h.id = id;
    });

    // 2. syntax highlight
    if (window.hljs) {
      content.querySelectorAll("pre code").forEach(function (el) {
        try { hljs.highlightElement(el); } catch (e) { /* unknown lang */ }
      });
    }

    // 3. task lists (mark up + disable so they look intentional, not editable)
    content.querySelectorAll('li > input[type=checkbox], li > p > input[type=checkbox]').forEach(function (cb) {
      cb.setAttribute("disabled", "");
      cb.classList.add("task-list-item-checkbox");
      var li = cb.closest("li");
      if (li) {
        li.classList.add("task-list-item");
        if (li.parentElement) li.parentElement.classList.add("contains-task-list");
      }
    });

    // 4. local images -> custom scheme served by Swift
    content.querySelectorAll("img").forEach(function (img) {
      var src = img.getAttribute("src") || "";
      if (!src || /^(https?:|data:|mdv-img:)/i.test(src)) return;
      img.setAttribute("src", "mdv-img://local" + encodeURI(toAbs(baseDir, src)));
      img.setAttribute("loading", "lazy");
    });

    // 5. rewrite local links to file:// so the Swift nav delegate can route them
    content.querySelectorAll("a[href]").forEach(function (a) {
      var href = a.getAttribute("href") || "";
      if (!href || href.charAt(0) === "#") return;            // in-page anchor
      if (/^(https?:|mailto:|tel:)/i.test(href)) return;      // external (handled on click)
      var frag = "", hi = href.indexOf("#");
      if (hi >= 0) { frag = href.slice(hi); href = href.slice(0, hi); }
      a.setAttribute("href", "file://" + encodeURI(toAbs(baseDir, href)) + frag);
    });
  }

  window.__render = function (md, baseDir, preserve) {
    var y = preserve ? window.scrollY : 0;
    var dirty = marked.parse(md || "");
    var clean = window.DOMPurify
      ? DOMPurify.sanitize(dirty, {
          ADD_TAGS: ["input"],
          ADD_ATTR: ["target", "id", "class", "start", "type", "checked",
                     "disabled", "align", "colspan", "rowspan", "title", "alt", "loading"]
        })
      : dirty;

    var content = document.getElementById("content");
    content.innerHTML = clean;
    decorate(content, baseDir || "");

    var empty = document.getElementById("empty");
    if (empty) empty.style.display = "none";
    content.style.display = "block";

    window.scrollTo(0, preserve ? y : 0);
    onScroll();
  };

  window.__showEmpty = function () {
    var content = document.getElementById("content");
    content.style.display = "none";
    content.innerHTML = "";
    var empty = document.getElementById("empty");
    if (empty) empty.style.display = "flex";
  };

  // hairline under the translucent bar once the page is scrolled
  function onScroll() {
    document.body.classList.toggle("scrolled", window.scrollY > 4);
  }
  window.addEventListener("scroll", onScroll, { passive: true });
  onScroll();
})();
