(() => {
  "use strict";

  const root = document.documentElement;
  const themeStorageKey = "queue-theme";
  const systemTheme = window.matchMedia("(prefers-color-scheme: dark)");
  const themeButtons = Array.from(document.querySelectorAll(".theme-menu button[data-theme-choice]"));
  const themeColorMeta = document.querySelector('meta[name="theme-color"]');

  const themeColorFor = (theme) => (theme === "dark" ? "#0f1014" : "#faf9f7");

  const applyTheme = (mode) => {
    const resolved = mode === "system" ? (systemTheme.matches ? "dark" : "light") : mode;

    root.dataset.theme = resolved;
    root.dataset.themeChoice = mode;

    if (themeColorMeta) {
      themeColorMeta.setAttribute("content", themeColorFor(resolved));
    }

    themeButtons.forEach((button) => {
      button.setAttribute("aria-pressed", String(button.dataset.themeChoice === mode));
    });
  };

  const initialMode = root.dataset.themeChoice || "system";
  applyTheme(initialMode);

  themeButtons.forEach((button) => {
    button.addEventListener("click", () => {
      const mode = button.dataset.themeChoice;
      applyTheme(mode);

      try {
        localStorage.setItem(themeStorageKey, mode);
      } catch (error) {
        // Private browsing or blocked storage falls back to the current session.
      }

      const openMenu = button.closest("details");
      if (openMenu) {
        openMenu.removeAttribute("open");
      }
    });
  });

  const onSystemThemeChange = () => {
    if (root.dataset.themeChoice === "system") {
      applyTheme("system");
    }
  };

  if (systemTheme.addEventListener) {
    systemTheme.addEventListener("change", onSystemThemeChange);
  } else if (systemTheme.addListener) {
    systemTheme.addListener(onSystemThemeChange);
  }

  document.addEventListener("click", (event) => {
    document.querySelectorAll("details.theme-switcher[open]").forEach((details) => {
      if (!details.contains(event.target)) {
        details.removeAttribute("open");
      }
    });
  });

  document.addEventListener("keydown", (event) => {
    if (event.key !== "Escape") {
      return;
    }

    document.querySelectorAll("details.theme-switcher[open]").forEach((details) => {
      details.removeAttribute("open");
    });
  });

  /* --- Header state ----------------------------------------------------- */

  const header = document.querySelector(".site-header");

  const updateHeader = () => {
    if (header) {
      header.classList.toggle("is-scrolled", window.scrollY > 6);
    }
  };

  updateHeader();
  window.addEventListener("scroll", updateHeader, { passive: true });

  /* --- Mobile navigation ------------------------------------------------ */

  const menuToggle = document.querySelector(".menu-toggle");
  const mobileNav = document.getElementById("mobile-nav");

  const closeMobileNav = () => {
    if (!menuToggle || !mobileNav) {
      return;
    }

    mobileNav.hidden = true;
    menuToggle.setAttribute("aria-expanded", "false");
    menuToggle.setAttribute("aria-label", "Open menu");
  };

  if (menuToggle && mobileNav) {
    menuToggle.addEventListener("click", () => {
      const isOpen = menuToggle.getAttribute("aria-expanded") === "true";

      if (isOpen) {
        closeMobileNav();
        return;
      }

      mobileNav.hidden = false;
      menuToggle.setAttribute("aria-expanded", "true");
      menuToggle.setAttribute("aria-label", "Close menu");
    });

    mobileNav.querySelectorAll("a").forEach((link) => {
      link.addEventListener("click", closeMobileNav);
    });

    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape") {
        closeMobileNav();
      }
    });

    const desktopQuery = window.matchMedia("(min-width: 861px)");
    const closeOnDesktop = (event) => {
      if (event.matches) {
        closeMobileNav();
      }
    };

    if (desktopQuery.addEventListener) {
      desktopQuery.addEventListener("change", closeOnDesktop);
    } else if (desktopQuery.addListener) {
      desktopQuery.addListener(closeOnDesktop);
    }
  }

  /* --- Screenshot tabs -------------------------------------------------- */

  const tabs = Array.from(document.querySelectorAll('[role="tab"]'));
  const panels = Array.from(document.querySelectorAll('[role="tabpanel"]'));

  const selectTab = (selectedTab) => {
    tabs.forEach((tab) => {
      const isSelected = tab === selectedTab;
      tab.setAttribute("aria-selected", String(isSelected));
      tab.tabIndex = isSelected ? 0 : -1;
    });

    panels.forEach((panel) => {
      panel.hidden = panel.id !== selectedTab.getAttribute("aria-controls");
    });
  };

  tabs.forEach((tab, index) => {
    tab.addEventListener("click", () => {
      selectTab(tab);
    });

    tab.addEventListener("keydown", (event) => {
      let targetIndex = index;

      if (event.key === "ArrowRight") {
        targetIndex = (index + 1) % tabs.length;
      } else if (event.key === "ArrowLeft") {
        targetIndex = (index - 1 + tabs.length) % tabs.length;
      } else if (event.key === "Home") {
        targetIndex = 0;
      } else if (event.key === "End") {
        targetIndex = tabs.length - 1;
      } else {
        return;
      }

      event.preventDefault();
      tabs[targetIndex].focus();
      selectTab(tabs[targetIndex]);
    });
  });

  /* --- Copy install command --------------------------------------------- */

  const copyText = async (text) => {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(text);
      return;
    }

    const fallbackField = document.createElement("textarea");
    fallbackField.value = text;
    fallbackField.setAttribute("readonly", "");
    fallbackField.style.position = "fixed";
    fallbackField.style.opacity = "0";
    document.body.appendChild(fallbackField);
    fallbackField.select();

    const copied = document.execCommand("copy");
    document.body.removeChild(fallbackField);

    if (!copied) {
      throw new Error("Copy command was not supported");
    }
  };

  document.querySelectorAll("[data-copy-target]").forEach((button) => {
    const originalLabel = button.textContent.trim();

    button.addEventListener("click", async () => {
      const target = document.getElementById(button.dataset.copyTarget);

      if (!target) {
        return;
      }

      try {
        await copyText(target.textContent.trim());
        button.textContent = "Copied";
        button.classList.add("is-copied");

        window.setTimeout(() => {
          button.textContent = originalLabel;
          button.classList.remove("is-copied");
        }, 1800);
      } catch (error) {
        button.textContent = "Select and copy";
      }
    });
  });

  /* --- Reveal on scroll ------------------------------------------------- */

  const revealItems = Array.from(document.querySelectorAll("[data-reveal]"));
  const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  if (revealItems.length && !reducedMotion && "IntersectionObserver" in window) {
    revealItems.forEach((item) => item.classList.add("reveal-ready"));

    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) {
            return;
          }

          entry.target.classList.add("is-visible");
          observer.unobserve(entry.target);
        });
      },
      {
        threshold: 0.12,
        rootMargin: "0px 0px -36px 0px",
      }
    );

    revealItems.forEach((item) => observer.observe(item));
  }

  /* --- Footer year ------------------------------------------------------ */

  const currentYear = new Date().getFullYear();

  document.querySelectorAll("[data-year]").forEach((element) => {
    element.textContent = String(currentYear);
  });
})();
