/* ============================================================
   Aavija demo scene engine — demo-only. Production script untouched.
   Routes:  #scene-1 … #scene-7
   Params:  ?animate=true  entrance playback (?ui=1 shows controls)
            ?bg=transparent  alpha background for compositing
            ?lang=en|gu     page copy language (default en)
            ?beat=N         pin scene-3 card N (static shots)
   Keys:    1-7 scenes · R replay · T transparent · U controls
   ============================================================ */
(function () {
  "use strict";

  var params = new URLSearchParams(location.search);
  var animate = params.get("animate") === "true";
  var lang = params.get("lang") === "gu" ? "gu" : "en";
  var transparent = params.get("bg") === "transparent";
  var uiOn = params.get("ui") === "1" || params.get("ui") === "true";
  var pinnedBeat = parseInt(params.get("beat") || "", 10);

  var stage = document.getElementById("stage");
  var sceneUI = document.getElementById("sceneUI");
  var origBody = document.body.className;
  var timers = [];
  var current = 1;
  var tagged4 = false;

  /* ---------- helpers ---------------------------------------------------- */
  function later(fn, ms) { timers.push(setTimeout(fn, ms)); }
  function clearTimers() { timers.forEach(clearTimeout); timers = []; }
  function addIn(el) { if (el) el.classList.add("in"); }

  function fit() {
    var s = Math.min(window.innerWidth / 1920, window.innerHeight / 1080);
    stage.style.setProperty("--s", s);
  }

  function restart(el) {
    if (!el) return;
    el.style.animation = "none";
    void el.offsetWidth;          // force reflow so the animation restarts
    el.style.animation = "";
  }

  function stagger(sel, base, step) {
    var els = Array.prototype.slice.call(document.querySelectorAll(sel));
    els.forEach(function (el, i) {
      later(function () { el.classList.add("in"); }, base + i * step);
    });
    return els.length;
  }

  function resetIns() {
    Array.prototype.forEach.call(document.querySelectorAll(".in"), function (el) {
      el.classList.remove("in");
    });
  }

  /* ---------- count-up (real numbers only; no-op when none match) -------- */
  var GU = ["૦", "૧", "૨", "૩", "૪", "૫", "૬", "૭", "૮", "૯"];
  function toGu(s) {
    return String(s).replace(/\d/g, function (d) { return GU[+d]; });
  }

  function toAsciiDigits(s) {
    return String(s).replace(/[૦-૯]/g, function (d) {
      return String(GU.indexOf(d));
    });
  }

  function countUp(root) {
    if (!root) return;
    var re = /^([0-9૦-૯][0-9૦-૯,.]*)\s*(%|MB|GB|KB|fps)?$/i;
    Array.prototype.forEach.call(root.querySelectorAll("*"), function (el) {
      if (el.children.length) return;                    // leaves only
      var m = (el.textContent || "").trim().match(re);
      if (!m) return;
      var raw = m[1], suffix = m[2] || "";
      var ascii = raw.replace(/[૦-૯]/g, function (d) { return String(GU.indexOf(d)); });
      var target = parseFloat(ascii.replace(/,/g, ""));
      if (isNaN(target)) return;
      var isGu = /[૦-૯]/.test(raw);
      var decimals = (ascii.split(".")[1] || "").length;
      var t0 = performance.now(), dur = 1100;
      function frame(t) {
        var p = Math.min(1, (t - t0) / dur);
        var e = 1 - Math.pow(1 - p, 3);
        var v = (target * e).toFixed(decimals);
        el.textContent = (isGu ? toGu(v) : v) + (suffix ? " " + suffix : "");
        if (p < 1) requestAnimationFrame(frame);
      }
      requestAnimationFrame(frame);
    });
  }

  function countUpScenes(n) {
    if (!animate) return;
    var roots = { 1: ["#top"], 7: ["#demo"] }[n];
    if (!roots) return;
    roots.forEach(function (sel) { countUp(document.querySelector(sel)); });
  }

  /* ---------- demo-only: English for hardcoded sim strings ---------------
     Production writes several simulation strings with innerText and ships
     static Gujarati in the mockup — none carry data-i18n, so English mode
     would show Gujarati mid-animation. Demo-only map + observer; the
     production file is never touched. Self-terminating: once a node is
     English the map no longer matches and no further write happens.       */
  var SIM_EN = {
    "શાંત (Idle)": "Idle",
    "આવી જા (તૈયાર)": "Aavija (Ready)",
    "આવી જા (Ready)": "Aavija (Ready)",
    "જતું છે (Sending…)": "Sending…",
    "GRAB ✊ પકડ્યું": "GRAB ✊",
    "પૂર્ણ ✓ (Done)": "Done ✓",
    "મોકલાઈ રહ્યું છે… (Streaming)": "Streaming…",
    "✨ હાથના ઇશારાનું સિમ્યુલેશન જુઓ": "✨ Simulate Gesture Transfer",
    "જોડાયેલ ✓ (Paired)": "Paired ✓",
    "આવતું છે ✨": "Incoming ✨",
    "જેસ્ચર મોડ:": "Gesture mode:",
    "ચાલુ": "On",
    "ટાર્ગેટ:": "Target:",
    "સ્થિતિ:": "Status:",
    "પિંચ અને ઝૂમ ઉપલબ્ધ": "Pinch & zoom available",
    "સ્થળ:": "Location:"
  };

  function enforceSimLang() {
    var root = document.getElementById("demo");
    if (!root) return;
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    var nodes = [];
    while (walker.nextNode()) nodes.push(walker.currentNode);
    nodes.forEach(function (n) {
      var raw = n.nodeValue, key = raw.trim();
      if (!key || !SIM_EN[key] || raw === SIM_EN[key]) return;
      var lead = raw.match(/^\s*/)[0], trail = raw.match(/\s*$/)[0];
      n.nodeValue = lead + SIM_EN[key] + trail;
    });
  }

  /* ---------- demo-only: English for architecture section -----------------
     Production hardcodes Gujarati digits in the step-number badges (they
     carry no data-i18n), and the English step_4_desc quotes the Gujarati
     badge literal `'આવતું છે ✨'`. Both are demo-only fixes so scene 4 reads
     as clean English; demo.js stays a byte-faithful copy of production.   */
  function enforceArchLang() {
    var arc = document.getElementById("architecture");
    if (!arc) return;
    var badges = arc.querySelectorAll(".grid > div > div:first-child");
    Array.prototype.forEach.call(badges, function (el) {
      var t = (el.textContent || "").trim();
      if (lang === "en" && /^[૦-૯]+$/.test(t)) el.textContent = toAsciiDigits(t);
      else if (lang === "gu" && /^[0-9]+$/.test(t)) el.textContent = toGu(t);
    });
    var d4 = arc.querySelector('[data-i18n="step_4_desc"]');
    if (d4) {
      // setLanguage('en') rewrites this from the dict each time, so re-quote
      // the badge literal in the active language
      if (lang === "en") {
        d4.textContent = d4.textContent.replace(/'આવતું છે ✨'/g, "'Incoming ✨'");
      } else if (lang === "gu") {
        d4.textContent = d4.textContent.replace(/'Incoming ✨'/g, "'આવતું છે ✨'");
      }
    }
  }

  /* ---------- scene 3: card beats ---------------------------------------- */
  function setBeat(n) {
    var beats = document.querySelectorAll(".scene-3 .beat");
    if (!beats.length) return;
    n = Math.min(Math.max(1, n), beats.length);
    Array.prototype.forEach.call(beats, function (b, i) {
      var on = i === n - 1;
      b.classList.toggle("active", on);
      if (on) restart(b.querySelector(".crop"));
    });
  }

  /* ---------- scene 2: chrome Ken Burns ---------------------------------- */
  function playChrome() {
    restart(document.querySelector(".chrome-block"));
  }

  /* ---------- scene 4: table → steps timeline ---------------------------- */
  function tagScene4() {
    if (tagged4) return;
    var cmp = document.getElementById("compare");
    var arc = document.getElementById("architecture");
    if (!cmp || !arc) return;
    tagged4 = true;

    Array.prototype.forEach.call(cmp.children, function (el) {
      if (el.querySelector("table")) el.classList.add("sc4-table");
      else if (el.tagName === "P") el.classList.add("sc4-note");
      else el.classList.add("sc4-head");
    });
    Array.prototype.forEach.call(cmp.querySelectorAll("thead tr, tbody tr"), function (el) {
      el.classList.add("sc4-row");
    });
    Array.prototype.forEach.call(arc.children, function (el, i) {
      if (i === 0) el.classList.add("sc4-head");
      else Array.prototype.forEach.call(el.children, function (c) { c.classList.add("sc4-step"); });
    });
  }

  function enterScene4() {
    var cmp = document.getElementById("compare");
    var arc = document.getElementById("architecture");
    if (!cmp || !arc) return;
    tagScene4();

    if (!animate) {
      arc.classList.remove("active");
      cmp.classList.add("active");
      return;
    }

    var rows = Array.prototype.slice.call(cmp.querySelectorAll(".sc4-row"));
    var steps = Array.prototype.slice.call(arc.querySelectorAll(".sc4-step"));
    arc.classList.remove("active");
    cmp.classList.add("active");

    later(function () { addIn(cmp.querySelector(".sc4-head")); }, 80);
    later(function () { addIn(cmp.querySelector(".sc4-table")); }, 300);
    rows.forEach(function (r, i) {
      later(function () { addIn(r); }, 550 + i * 95);
    });
    later(function () { addIn(cmp.querySelector(".sc4-note")); },
      550 + rows.length * 95 + 200);

    later(function () {
      cmp.classList.remove("active");
      arc.classList.add("active");
      addIn(arc.querySelector(".sc4-head"));
      steps.forEach(function (s, i) {
        later(function () { addIn(s); }, 250 + i * 170);
      });
      later(function () { countUp(arc); }, 250 + steps.length * 170 + 300);
    }, 6800);
  }

  /* ---------- scene 7: auto-run the real gesture simulation -------------- */
  function autoSim() {
    if (typeof runSimulation !== "function") return;
    var btn = document.getElementById("simBtn");
    if (btn && !btn.disabled) runSimulation();
  }

  /* ---------- scene router ------------------------------------------------ */
  function applyBody() {
    var cls = origBody + " sc-" + current;
    if (animate) cls += " anim";
    if (transparent) cls += " bg-transparent";
    if (uiOn) cls += " ui-on";
    document.body.className = cls;
    if (sceneUI) {
      sceneUI.hidden = !uiOn;
      Array.prototype.forEach.call(sceneUI.querySelectorAll("a"), function (a) {
        a.classList.toggle("on", a.getAttribute("href") === "#scene-" + current);
      });
    }
  }

  function enter(n) {
    clearTimers();
    resetIns();
    current = n;
    applyBody();
    void document.body.offsetWidth;   // flush styles so transitions run

    if (n === 1) {
      if (animate) {
        stagger("#stage > header.site-header", 60, 0);
        stagger("#top > *", 260, 110);
        stagger("#demo > *", 480, 110);
        stagger("#demo .glass-card > *", 700, 160);
        later(function () { countUpScenes(1); }, 1300);
      }
    } else if (n === 2) {
      playChrome();
    } else if (n === 3) {
      if (animate) {
        later(function () { setBeat(1); }, 350);
        later(function () { setBeat(2); }, 3150);
        later(function () { setBeat(3); }, 5950);
        later(function () { setBeat(4); }, 8750);
      } else {
        setBeat(isFinite(pinnedBeat) ? pinnedBeat : 1);
      }
    } else if (n === 4) {
      enterScene4();
    } else if (n === 5) {
      if (animate) stagger(".s5-item", 200, 260);
    } else if (n === 6) {
      if (animate) stagger(".s6-phone", 200, 240);
    } else if (n === 7) {
      if (animate) {
        addIn(document.getElementById("demo")); // #demo matches .anim #top > *
        stagger("#demo > *", 80, 110);
        stagger("#demo .glass-card > *", 550, 160);
        later(function () { countUpScenes(7); }, 1400);
        later(autoSim, 1700);
      }
    }
  }

  function parseHash() {
    var m = (location.hash || "").match(/scene-([1-7])/);
    return m ? parseInt(m[1], 10) : 1;
  }

  /* ---------- events ------------------------------------------------------ */
  window.addEventListener("resize", fit);
  window.addEventListener("hashchange", function () { enter(parseHash()); });

  // anchors inside the stage must never navigate or scroll the demo
  stage.addEventListener("click", function (e) {
    var a = e.target.closest && e.target.closest("a[href^='#']");
    if (a) { e.preventDefault(); e.stopPropagation(); }
  }, true);

  window.addEventListener("keydown", function (e) {
    if (e.metaKey || e.ctrlKey || e.altKey) return;
    var k = e.key;
    if (k >= "1" && k <= "7") location.hash = "scene-" + k;
    else if (k === "r" || k === "R") enter(current);
    else if (k === "t" || k === "T") { transparent = !transparent; applyBody(); }
    else if (k === "u" || k === "U") { uiOn = !uiOn; applyBody(); }
  });

  if (sceneUI) {
    var replay = document.getElementById("uiReplay");
    var bg = document.getElementById("uiBg");
    if (replay) replay.addEventListener("click", function () { enter(current); });
    if (bg) bg.addEventListener("click", function () { transparent = !transparent; applyBody(); });
  }

  /* ---------- init -------------------------------------------------------- */
  fit();
  if (typeof setLanguage === "function") {
    var _setLanguage = setLanguage;
    // re-apply the demo-only arch fix after any language change (init or the
    // production ગુજરાતી/English buttons)
    setLanguage = function (l) { _setLanguage(l); lang = l; enforceArchLang(); };
    setLanguage(lang);                                 // production i18n
  }
  if (lang === "en") {
    enforceSimLang();
    var simRoot = document.getElementById("demo");
    if (simRoot && typeof MutationObserver !== "undefined") {
      new MutationObserver(enforceSimLang).observe(simRoot, {
        subtree: true, childList: true, characterData: true
      });
    }
  }
  enter(parseHash());
})();
