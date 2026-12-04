/* PhotoSpot site — vanilla, no build step. */
(() => {
  "use strict";

  const REPO = "0x-Shadow/PhotoSpots";

  const SPOTS = [
    {
      id: "senhora-monte",
      name: "Miradouro da Senhora do Monte",
      lat: 38.7223,
      lng: -9.1335,
      best: "Golden hour",
      tags: ["skyline", "sunset", "date"],
      rating: 4.9,
      saves: 214,
      img: "assets/img/hero.jpg",
      note: "Highest viewpoint in Alfama. The whole city falls away toward the river — arrive 45 minutes before sunset and set up against the stone wall.",
    },
    {
      id: "santa-luzia",
      name: "Miradouro de Santa Luzia",
      lat: 38.7121,
      lng: -9.1305,
      best: "Morning light",
      tags: ["tiles", "street", "date"],
      rating: 4.8,
      saves: 168,
      img: "assets/img/spot-luzia.jpg",
      note: "Blue-and-white azulejo wall framed by bougainvillea. Best in soft morning light before the tour groups arrive.",
    },
    {
      id: "praca-comercio",
      name: "Praça do Comércio",
      lat: 38.7077,
      lng: -9.1365,
      best: "Blue hour",
      tags: ["architecture", "symmetry", "date"],
      rating: 4.9,
      saves: 192,
      img: "assets/img/spot-comercio.jpg",
      note: "Symmetrical arch and riverside square. Stand under Rua Augusta Arch to frame the whole plaza.",
    },
    {
      id: "belem-tower",
      name: "Belém Tower",
      lat: 38.6916,
      lng: -9.216,
      best: "Sunset",
      tags: ["landmark", "water", "skyline"],
      rating: 4.7,
      saves: 143,
      img: "assets/img/spot-belem.jpg",
      note: "Shoot from the far side of the water for the full silhouette. Low tide exposes reflective sand.",
    },
    {
      id: "lx-factory",
      name: "LX Factory",
      lat: 38.7033,
      lng: -9.1786,
      best: "Afternoon",
      tags: ["street", "industrial", "friends"],
      rating: 4.6,
      saves: 97,
      img: "assets/img/spot-lx.jpg",
      note: "Industrial chic under the 25 de Abril bridge — murals, neon signs, and gritty textures.",
    },
    {
      id: "tram-28",
      name: "Tram 28 at Graça",
      lat: 38.7169,
      lng: -9.1332,
      best: "Golden hour",
      tags: ["street", "sunset", "friends"],
      rating: 4.8,
      saves: 176,
      img: "assets/img/spot-tram.jpg",
      note: "The classic yellow tram shot. Stand on the pavement bend and wait for the tram to crest the hill.",
    },
    {
      id: "castelo",
      name: "Castelo de São Jorge",
      lat: 38.7139,
      lng: -9.1335,
      best: "Sunset",
      tags: ["skyline", "sunset", "landmark"],
      rating: 4.7,
      saves: 131,
      img: "assets/img/spot-graca.jpg",
      note: "Ramparts look straight down over the red rooftops. Golden hour hits the castle walls first.",
    },
    {
      id: "augusta-arch",
      name: "Rua Augusta Arch",
      lat: 38.7101,
      lng: -9.1394,
      best: "Blue hour",
      tags: ["architecture", "symmetry"],
      rating: 4.6,
      saves: 88,
      img: "assets/img/spot-comercio.jpg",
      note: "Perfect one-point perspective down Rua Augusta. Tripod recommended after dark.",
    },
    {
      id: "pink-street",
      name: "Pink Street",
      lat: 38.7075,
      lng: -9.1458,
      best: "Night",
      tags: ["street", "nightlife", "friends"],
      rating: 4.5,
      saves: 120,
      img: "assets/img/spot-pink.jpg",
      note: "Pink cobbles and yellow umbrellas. Empty and clean at dawn, buzzing with neon after dark.",
    },
    {
      id: "santa-justa",
      name: "Elevador de Santa Justa",
      lat: 38.7121,
      lng: -9.139,
      best: "Blue hour",
      tags: ["architecture", "iron"],
      rating: 4.4,
      saves: 74,
      img: "assets/img/spot-luzia.jpg",
      note: "Gothic iron lift against the rooftops. Shoot from the upper terrace, not the street below.",
    },
    {
      id: "cais-colunas",
      name: "Cais das Colunas",
      lat: 38.7066,
      lng: -9.144,
      best: "Blue hour",
      tags: ["water", "reflection", "date"],
      rating: 4.7,
      saves: 102,
      img: "assets/img/spot-pink.jpg",
      note: "Two marble columns walking into the Tagus. Reflections pool around your feet at high tide.",
    },
    {
      id: "graca-rooftops",
      name: "Graça Rooftop Ledge",
      lat: 38.7185,
      lng: -9.1347,
      best: "Golden hour",
      tags: ["skyline", "hidden gem", "sunset"],
      rating: 4.9,
      saves: 58,
      img: "assets/img/spot-graca.jpg",
      note: "A quiet residential ledge most tourists walk past. Full river view with no one behind you.",
    },
  ];

  /* Real coordinates → position on the map artwork. The projection is inset
     so no pin lands in the river band or underneath the spot card: x 6–94%,
     y 8–68% of the frame. */
  const BOUNDS = { west: -9.235, east: -9.12, south: 38.683, north: 38.727 };
  const INSET = { x: 6, width: 88, y: 8, height: 60 };
  const project = (spot) => ({
    x:
      INSET.x +
      ((spot.lng - BOUNDS.west) / (BOUNDS.east - BOUNDS.west)) * INSET.width,
    y:
      INSET.y +
      ((BOUNDS.north - spot.lat) / (BOUNDS.north - BOUNDS.south)) * INSET.height,
  });

  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));
  const el = (tag, cls, text) => {
    const node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text) node.textContent = text;
    return node;
  };

  /* ── header ───────────────────────────────────────────────── */
  const head = $("#site-head");
  const onScroll = () => head.classList.toggle("is-stuck", window.scrollY > 24);
  window.addEventListener("scroll", onScroll, { passive: true });
  onScroll();

  const menuBtn = $("#menu-btn");
  const mobileNav = $("#mobile-nav");
  menuBtn.addEventListener("click", () => {
    const open = menuBtn.getAttribute("aria-expanded") === "true";
    menuBtn.setAttribute("aria-expanded", String(!open));
    mobileNav.hidden = open;
  });
  $$("#mobile-nav a").forEach((a) =>
    a.addEventListener("click", () => {
      menuBtn.setAttribute("aria-expanded", "false");
      mobileNav.hidden = true;
    }),
  );

  /* ── active section in the nav ────────────────────────────── */
  const navLinks = $$('.site-nav a[href^="#"]');
  if (navLinks.length && "IntersectionObserver" in window) {
    const spy = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          navLinks.forEach((link) =>
            link.setAttribute(
              "aria-current",
              String(link.getAttribute("href") === `#${entry.target.id}`),
            ),
          );
        });
      },
      { rootMargin: "-45% 0px -50% 0px" },
    );
    ["explore", "spots", "inside", "download"].forEach((id) => {
      const section = document.getElementById(id);
      if (section) spy.observe(section);
    });
  }

  /* ── reveal on scroll ─────────────────────────────────────── */
  const reveals = $$(".reveal");
  if ("IntersectionObserver" in window) {
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          entry.target.classList.add("is-in");
          io.unobserve(entry.target);
        });
      },
      { rootMargin: "0px 0px -12% 0px", threshold: 0.08 },
    );
    reveals.forEach((node) => io.observe(node));
  } else {
    reveals.forEach((node) => node.classList.add("is-in"));
  }

  /* ── pointer parallax on the hero phone ───────────────────── */
  const stage = $("#hero-stage");
  const phone = $("#hero-phone");
  const reduce = window.matchMedia("(prefers-reduced-motion: reduce)");
  const fine = window.matchMedia("(hover: hover) and (pointer: fine)");

  if (stage && phone && fine.matches) {
    let frame = 0;
    stage.addEventListener("pointermove", (event) => {
      if (reduce.matches) return;
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(() => {
        const box = stage.getBoundingClientRect();
        const px = (event.clientX - box.left) / box.width - 0.5;
        const py = (event.clientY - box.top) / box.height - 0.5;
        phone.style.transform = `rotateY(${-15 + px * 13}deg) rotateX(${7 - py * 11}deg) rotateZ(${1.4 + px * 2}deg) translateY(${py * -8}px)`;
      });
    });
    stage.addEventListener("pointerleave", () => {
      cancelAnimationFrame(frame);
      phone.style.transform = "";
    });
  }

  /* ── the explorer ─────────────────────────────────────────── */
  const pinsWrap = $("#map-pins");
  const listWrap = $("#spot-list");
  const card = $("#map-card");
  let selectedId = null;
  let filter = "all";

  const matches = (spot, key) => {
    if (key === "all") return true;
    if (key === "sunset") return spot.best === "Golden hour" || spot.best === "Sunset";
    return spot.tags.includes(key);
  };

  function renderCard(spot) {
    if (!spot) {
      card.classList.remove("is-on");
      card.innerHTML = "";
      return;
    }
    card.classList.add("is-on");
    card.innerHTML = `
      <img src="${spot.img}" alt="${spot.name} at ${spot.best.toLowerCase()}" width="92" height="112" loading="lazy" />
      <div class="map__card__body">
        <p class="map__card__time"><span class="dot dot--amber"></span>${spot.best}</p>
        <h3>${spot.name}</h3>
        <p>${spot.note}</p>
        <div class="map__card__row">
          <span class="map__card__stat">★ ${spot.rating.toFixed(1)}</span>
          <span class="map__card__tag">${spot.tags[0]}</span>
          <a class="map__card__link" href="https://www.openstreetmap.org/?mlat=${spot.lat}&mlon=${spot.lng}#map=17/${spot.lat}/${spot.lng}" target="_blank" rel="noreferrer noopener">
            Directions
            <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 17 17 7M9 7h8v8" /></svg>
          </a>
        </div>
      </div>`;
  }

  function select(id, { scroll = false } = {}) {
    selectedId = id;
    const spot = SPOTS.find((s) => s.id === id) || null;
    $$(".map__pin", pinsWrap).forEach((pin) =>
      pin.classList.toggle("is-on", pin.dataset.id === id),
    );
    $$(".spot-item", listWrap).forEach((item) =>
      item.setAttribute("aria-pressed", String(item.dataset.id === id)),
    );
    renderCard(spot);
    if (scroll && spot) {
      const pin = $(`.map__pin[data-id="${id}"]`, pinsWrap);
      if (pin && window.matchMedia("(max-width: 1020px)").matches) {
        pin.scrollIntoView({ block: "center", behavior: "smooth" });
      }
    }
  }

  function renderPins() {
    pinsWrap.innerHTML = "";
    SPOTS.forEach((spot) => {
      const { x, y } = project(spot);
      const pin = el("button", "map__pin");
      pin.type = "button";
      pin.dataset.id = spot.id;
      pin.style.left = `${x}%`;
      pin.style.top = `${y}%`;
      pin.setAttribute("aria-pressed", "false");
      pin.setAttribute("aria-label", `${spot.name} — ${spot.best}`);
      const label = el("span", "map__pin__label", `${spot.name} · ${spot.best}`);
      pin.appendChild(label);
      pin.addEventListener("click", () => select(spot.id));
      pinsWrap.appendChild(pin);
    });
  }

  function renderList() {
    listWrap.innerHTML = "";
    const visible = SPOTS.filter((spot) => matches(spot, filter));
    if (!visible.length) {
      const li = el("li");
      li.append(el("p", "spot-item__meta", "No spots in this filter yet."));
      listWrap.appendChild(li);
      return;
    }
    visible.forEach((spot, index) => {
      const li = el("li");
      const btn = el("button", "spot-item");
      btn.type = "button";
      btn.dataset.id = spot.id;
      btn.setAttribute("aria-pressed", String(spot.id === selectedId));
      btn.innerHTML = `
        <span class="spot-item__idx">${String(index + 1).padStart(2, "0")}</span>
        <span>
          <span class="spot-item__name">${spot.name}</span>
          <span class="spot-item__meta">${spot.best} · ${spot.saves} saves</span>
        </span>
        <span class="spot-item__score">★ ${spot.rating.toFixed(1)}</span>`;
      btn.addEventListener("click", () => select(spot.id));
      li.appendChild(btn);
      listWrap.appendChild(li);
    });
  }

  $$(".filter").forEach((btn) =>
    btn.addEventListener("click", () => {
      filter = btn.dataset.filter;
      $$(".filter").forEach((other) => {
        const on = other === btn;
        other.classList.toggle("is-on", on);
        other.setAttribute("aria-pressed", String(on));
      });
      renderList();
    }),
  );

  renderPins();
  renderList();
  select(SPOTS[0].id);

  /* ── gallery ──────────────────────────────────────────────── */
  const GALLERY = [
    { id: "graca-rooftops", img: "assets/img/spot-graca.jpg", alt: "Red rooftops and the river from the Graça ledge at sunrise", meta: "Graça · Golden hour" },
    { id: "santa-luzia", img: "assets/img/spot-luzia.jpg", alt: "Azulejo tiled terrace with bougainvillea in morning light", meta: "Santa Luzia · Morning" },
    { id: "tram-28", img: "assets/img/spot-tram.jpg", alt: "A yellow tram climbing a steep cobbled street", meta: "Graça · Golden hour" },
    { id: "belem-tower", img: "assets/img/spot-belem.jpg", alt: "Belém Tower silhouetted at sunset over reflective sand", meta: "Belém · Sunset" },
    { id: "pink-street", img: "assets/img/spot-pink.jpg", alt: "Pink Street glowing with neon after rain", meta: "Cais do Sodré · Night" },
    { id: "praca-comercio", img: "assets/img/spot-comercio.jpg", alt: "Praça do Comércio arch at blue hour", meta: "Baixa · Blue hour" },
    { id: "lx-factory", img: "assets/img/spot-lx.jpg", alt: "Street art murals in the LX Factory courtyard", meta: "Alcântara · Afternoon" },
    { id: "senhora-monte", img: "assets/img/hero.jpg", alt: "The Lisbon skyline at golden hour from Senhora do Monte", meta: "Alfama · Golden hour" },
  ];

  const gallery = $("#gallery");
  GALLERY.forEach((item) => {
    const btn = el("button", "gal");
    btn.type = "button";
    btn.dataset.id = item.id;
    btn.innerHTML = `
      <img src="${item.img}" alt="${item.alt}" loading="lazy" />
      <span class="gal__info">
        <span>
          <span class="gal__name">${item.meta.split(" · ")[0]}</span>
          <span class="gal__meta">${item.meta.split(" · ")[1]}</span>
        </span>
        <span class="gal__plus" aria-hidden="true">
          <svg viewBox="0 0 24 24"><path d="M12 6v12M6 12h12" /></svg>
        </span>
      </span>`;
    btn.setAttribute("aria-label", `${item.meta} — show on the map`);
    btn.addEventListener("click", () => {
      select(item.id);
      $("#explore").scrollIntoView({ behavior: "smooth", block: "start" });
    });
    gallery.appendChild(btn);
  });

  /* ── inside-app tabs ──────────────────────────────────────── */
  const tabs = $$(".tab");
  const screens = $$("#app-screen .screen");
  tabs.forEach((tab) => {
    tab.addEventListener("click", () => {
      const name = tab.dataset.screen;
      tabs.forEach((other) => {
        const on = other === tab;
        other.classList.toggle("is-on", on);
        other.setAttribute("aria-selected", String(on));
      });
      screens.forEach((screen) =>
        screen.classList.toggle("is-on", screen.dataset.screen === name),
      );
    });
  });

  /* ── latest release ───────────────────────────────────────── */
  const tag = $("#release-tag");
  const primary = $("#dl-primary");
  fetch(`https://api.github.com/repos/${REPO}/releases/latest`)
    .then((res) => (res.ok ? res.json() : null))
    .then((release) => {
      if (!release || !release.tag_name) return;
      if (tag) tag.textContent = release.tag_name;
      const apk = (release.assets || []).find((asset) => asset.name.endsWith(".apk"));
      if (apk && primary) primary.href = apk.browser_download_url;
    })
    .catch(() => {
      /* offline or rate-limited: the static link to /releases/latest still works */
    });
})();
