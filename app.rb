# frozen_string_literal: true

require "rutilus"

views_dir = __dir__ ? File.expand_path("views", __dir__) : nil
APP = Rutilus::App.new(views: views_dir && Dir.exist?(views_dir) ? views_dir : nil)

# Official pure Ruby Flame SVG mark served at /favicon.svg.
FAVICON_SVG = <<~SVG.freeze
  <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="128" height="128" fill="none">
    <defs>
      <linearGradient id="rutilus-flame" x1="64" y1="14" x2="102" y2="74" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color="#ffd166"/>
        <stop offset="55%" stop-color="#f59e42"/>
        <stop offset="100%" stop-color="#e87a24"/>
      </linearGradient>
      <linearGradient id="rutilus-left-top" x1="26" y1="74" x2="58" y2="38" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color="#d62839"/>
        <stop offset="100%" stop-color="#ef3b4c"/>
      </linearGradient>
      <linearGradient id="rutilus-left-bot" x1="26" y1="74" x2="64" y2="112" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color="#b5172b"/>
        <stop offset="100%" stop-color="#8c1020"/>
      </linearGradient>
      <linearGradient id="rutilus-right-bot" x1="102" y1="74" x2="64" y2="112" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color="#e63946"/>
        <stop offset="100%" stop-color="#c41e32"/>
      </linearGradient>
    </defs>
    <polygon points="64,14 102,74 83,74 54.5,29" fill="url(#rutilus-flame)"/>
    <polygon points="48.8,38 58.3,53 45,74 26,74" fill="url(#rutilus-left-top)"/>
    <polygon points="26,74 45,74 64,93 64,112" fill="url(#rutilus-left-bot)"/>
    <polygon points="83,74 102,74 64,112 64,93" fill="url(#rutilus-right-bot)"/>
  </svg>
SVG

# Progressive enhancement script served at /app.js (keeps CSP script-src strictly 'self').
APP_JS = <<~JS.freeze
  (() => {
    // Theme toggle with localStorage persistence.
    const themeBtn = document.getElementById("themeToggle");
    const themeMeta = document.querySelector('meta[name="theme-color"]');

    function applyTheme(theme) {
      document.documentElement.setAttribute("data-theme", theme);
      if (themeBtn) {
        themeBtn.textContent = theme === "dark" ? "[LIGHT]" : "[DARK]";
        themeBtn.setAttribute("aria-pressed", String(theme === "light"));
      }
      if (themeMeta) {
        themeMeta.setAttribute("content", theme === "dark" ? "#080708" : "#f7f4f0");
      }
      try {
        localStorage.setItem("rutilus-theme", theme);
      } catch (_) {}
    }

    try {
      const saved = localStorage.getItem("rutilus-theme");
      if (saved === "light" || saved === "dark") applyTheme(saved);
    } catch (_) {}

    if (themeBtn) {
      themeBtn.addEventListener("click", () => {
        const current = document.documentElement.getAttribute("data-theme");
        applyTheme(current === "dark" ? "light" : "dark");
      });
    }

    // Copy install command button.
    const copyBtn = document.getElementById("copyCli");
    if (copyBtn) {
      copyBtn.addEventListener("click", async () => {
        const cmd = copyBtn.getAttribute("data-copy") || "gem install rutilus && rutilus new my-app";
        try {
          if (!navigator.clipboard || typeof navigator.clipboard.writeText !== "function") {
            throw new Error("Clipboard API unavailable");
          }
          await navigator.clipboard.writeText(cmd);
          copyBtn.textContent = "Copied";
        } catch (_) {
          const cliEl = copyBtn.previousElementSibling;
          if (cliEl && window.getSelection && document.createRange) {
            const range = document.createRange();
            range.selectNodeContents(cliEl);
            const sel = window.getSelection();
            sel.removeAllRanges();
            sel.addRange(range);
          }
          copyBtn.textContent = "Copy failed";
        }
        window.setTimeout(() => {
          copyBtn.textContent = "Copy";
        }, 1600);
      });
    }

    // Interactive code example tabs (toggles server-rendered <pre> panels without innerHTML).
    const tabButtons = document.querySelectorAll("[data-code-tab]");
    const tabPanels = document.querySelectorAll("[data-code-panel]");
    const codeTitle = document.getElementById("codeTitle");

    tabButtons.forEach((btn) => {
      btn.addEventListener("click", () => {
        const target = btn.getAttribute("data-code-tab");
        const title = btn.getAttribute("data-code-title");

        tabButtons.forEach((b) => {
          const active = b === btn;
          b.classList.toggle("active", active);
          b.setAttribute("aria-selected", String(active));
        });

        tabPanels.forEach((panel) => {
          panel.hidden = panel.getAttribute("data-code-panel") !== target;
        });

        if (codeTitle && title) {
          codeTitle.textContent = title;
        }
      });
    });
  })();
JS

# Apply standard security headers with a strict CSP (no unsafe-inline scripts).
APP.use(
  &Rutilus::Middleware.secure_headers(
    csp: [
      "default-src 'none'",
      "script-src 'self'",
      "style-src 'unsafe-inline' https://fonts.googleapis.com",
      "font-src https://fonts.gstatic.com",
      "img-src 'self'",
      "base-uri 'none'",
      "form-action 'none'",
      "frame-ancestors 'none'"
    ].join("; ")
  )
)

APP.get "/" do |c|
  c.erb(:index, locals: {
    version: Rutilus::VERSION,
    ruby_version: RUBY_VERSION
  })
end

APP.get "/status" do |c|
  c.json({
    framework: "Rutilus",
    version: Rutilus::VERSION,
    ruby_version: RUBY_VERSION,
    platform: RUBY_PLATFORM,
    architecture: "sans-io-fiber-effects",
    runtime: "cloudflare-workers"
  })
end

APP.get "/favicon.svg" do
  Rutilus::Response.new(
    status: 200,
    headers: {
      "content-type" => "image/svg+xml; charset=utf-8",
      "cache-control" => "public, max-age=86400"
    },
    body: FAVICON_SVG
  )
end

APP.get "/app.js" do
  Rutilus::Response.new(
    status: 200,
    headers: {
      "content-type" => "application/javascript; charset=utf-8",
      "cache-control" => "public, max-age=3600"
    },
    body: APP_JS
  )
end

APP.not_found do |c|
  c.text("Not Found", status: 404)
end

APP.itself
