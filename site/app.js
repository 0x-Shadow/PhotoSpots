/* PhotoSpot site — vanilla, no build step. */
(() => {
  "use strict";

  const REPO = "0x-Shadow/PhotoSpots";

  const SPOTS = [
    {
      id: "senhora-monte",
      name: "Miradouro da Senhora do Monte",
      lat: 38.7192,
      lng: -9.1325,
      best: "Golden hour",
      tags: ["skyline", "sunset", "date"],
      rating: 4.9,
      saves: 214,
      img: "assets/img/hero.jpg",
      note: "Highest viewpoint in the city. The whole of Lisbon falls away toward the river — arrive 45 minutes before sunset and set up against the stone wall.",
    },
    {
      id: "santa-luzia",
      name: "Miradouro de Santa Luzia",
      lat: 38.7117,
      lng: -9.1303,
      best: "Morning light",
      tags: ["tiles", "street", "date"],
      rating: 4.8,
      saves: 168,
      img: "assets/img/spot-luzia.jpg",
      note: "Blue-and-white azulejo wall framed by bougainvillea. Best in soft morning light, before the tour groups arrive.",
    },
    {
      id: "praca-comercio",
      name: "Praça do Comércio",
      lat: 38.7075,
      lng: -9.1364,
      best: "Blue hour",
      tags: ["architecture", "symmetry", "date"],
      rating: 4.9,
      saves: 192,
      img: "assets/img/spot-comercio.jpg",
      note: "Symmetrical arch and riverside square. Stand under the Rua Augusta arch to frame the whole plaza.",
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
      note: "Industrial bones under the 25 de Abril bridge — murals, signs and gritty texture in every direction.",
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
      note: "The classic yellow tram. Stand on the pavement on the bend and wait for it to crest the hill.",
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

  /* Both basemaps were rendered from OSM tiles for exactly these boxes, so
     real coordinates project onto them linearly. The portrait crop exists so a
     phone-shaped frame shows every pin instead of cropping the west end. */
  const MAPS = {
    wide: {
      src: "assets/img/map.jpg",
      w: 1900,
      h: 927,
      bounds: { west: -9.226, east: -9.124, south: 38.6876, north: 38.7264 },
    },
    tall: {
      src: "assets/img/map-tall.jpg",
      w: 1200,
      h: 801,
      bounds: { west: -9.226, east: -9.126, south: 38.6815, north: 38.7336 },
    },
  };
  const TALL = window.matchMedia("(max-width: 620px)");
  let map = TALL.matches ? MAPS.tall : MAPS.wide;

  const mercY = (lat) => {
    const r = (lat * Math.PI) / 180;
    return Math.log(Math.tan(Math.PI / 4 + r / 2));
  };

  function project(spot) {
    const b = map.bounds;
    const top = mercY(b.north);
    const bottom = mercY(b.south);
    return {
      u: (spot.lng - b.west) / (b.east - b.west),
      v: (top - mercY(spot.lat)) / (top - bottom),
    };
  }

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
  const onScroll = () => head.classList.toggle("is-stuck", window.scrollY > 40);
  window.addEventListener("scroll", onScroll, { passive: true });
  onScroll();

  /* ── scroll parallax (transform only, compositor) ─────────── */
  const mastheadPhoto = $(".masthead__photo");
  const downloadPhoto = $(".download__photo");
  const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
  if (!reduceMotion.matches) {
    let ticking = false;
    const updateParallax = () => {
      ticking = false;
      const y = window.scrollY;
      if (mastheadPhoto) {
        const limit = window.innerHeight * 0.9;
        const p = Math.min(y, limit) / limit;
        mastheadPhoto.style.transform = `translate3d(0, ${p * 60}px, 0)`;
      }
      if (downloadPhoto) {
        const rect = downloadPhoto.getBoundingClientRect();
        const vh = window.innerHeight;
        const p = (vh - rect.top) / (vh + rect.height);
        const clamped = Math.max(0, Math.min(1, p));
        downloadPhoto.style.transform = `translate3d(0, ${(clamped - 0.5) * -40}px, 0)`;
      }
    };
    const onParallax = () => {
      if (ticking) return;
      ticking = true;
      requestAnimationFrame(updateParallax);
    };
    window.addEventListener("scroll", onParallax, { passive: true });
    updateParallax();
  }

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
  const navLinks = $$('.nav__links a[href^="#"]');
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
    ["map", "photographs", "app", "download"].forEach((id) => {
      const section = document.getElementById(id);
      if (section) spy.observe(section);
    });
  }

  /* ── the golden hour, in Lisbon ───────────────────────────── */
  (function goldenHour() {
    const out = $("#golden-hour");
    if (!out) return;
    const lat = 38.7223;
    const lng = -9.1393;
    const now = new Date();
    const start = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
    const day = Math.floor((start - Date.UTC(now.getUTCFullYear(), 0, 0)) / 86400000);
    const phi = (lat * Math.PI) / 180;
    const decl = (23.44 * Math.PI) / 180 * Math.sin((2 * Math.PI * (day - 81)) / 365);
    const cosH =
      (Math.sin((-0.833 * Math.PI) / 180) - Math.sin(phi) * Math.sin(decl)) /
      (Math.cos(phi) * Math.cos(decl));
    if (Math.abs(cosH) > 1) return;
    const H = (Math.acos(cosH) * 180) / Math.PI / 15;
    const B = (2 * Math.PI * (day - 81)) / 364;
    const eot = 9.87 * Math.sin(2 * B) - 7.53 * Math.cos(B) - 1.5 * Math.sin(B);
    const noonUTC = 12 - lng / 15 - eot / 60;
    const sunset = Date.UTC(
      now.getUTCFullYear(),
      now.getUTCMonth(),
      now.getUTCDate(),
    ) + (noonUTC + H) * 3600000;
    const golden = new Date(sunset - 40 * 60000);
    let label;
    try {
      label = new Intl.DateTimeFormat("en-GB", {
        hour: "2-digit",
        minute: "2-digit",
        hour12: false,
        timeZone: "Europe/Lisbon",
      }).format(golden);
    } catch (error) {
      label = `${golden.getUTCHours()}:${String(golden.getUTCMinutes()).padStart(2, "0")}`;
    }
    out.textContent = label;
  })();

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
        phone.style.transform = `rotateY(${-16 + px * 12}deg) rotateX(${6 - py * 10}deg) rotateZ(${1.5 + px * 2}deg) translateY(${py * -6}px)`;
      });
    });
    stage.addEventListener("pointerleave", () => {
      cancelAnimationFrame(frame);
      phone.style.transform = "";
    });
  }

  /* ── the atlas ────────────────────────────────────────────── */
  const atlas = $("#atlas");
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

  /* Pins live in the image's coordinate space. `cover` on the image crops it
     to the frame, so measure the real rendered box before placing them. */
  function layoutPins() {
    if (!atlas) return;
    const rect = atlas.getBoundingClientRect();
    if (!rect.width || !rect.height) return;
    const scale = Math.max(rect.width / map.w, rect.height / map.h);
    const w = map.w * scale;
    const h = map.h * scale;
    const ox = (rect.width - w) / 2;
    const oy = (rect.height - h) / 2;
    $$(".map__pin", pinsWrap).forEach((pin) => {
      const spot = SPOTS.find((s) => s.id === pin.dataset.id);
      if (!spot) return;
      const { u, v } = project(spot);
      pin.style.left = `${ox + u * w}px`;
      pin.style.top = `${oy + v * h}px`;
    });
  }

  function renderCard(spot) {
    if (!spot) {
      card.classList.remove("is-on");
      card.innerHTML = "";
      return;
    }
    card.classList.add("is-on");
    card.innerHTML = `
      <img src="${spot.img}" alt="${spot.name} at ${spot.best.toLowerCase()}" width="78" height="96" loading="lazy" />
      <div class="map__card__body">
        <p class="map__card__time">${spot.best}</p>
        <h3>${spot.name}</h3>
        <p>${spot.note}</p>
        <div class="map__card__row">
          <span class="map__card__stat">★ ${spot.rating.toFixed(1)}</span>
          <span class="map__card__tag">${spot.saves} saves</span>
          <a class="map__card__link" href="https://www.openstreetmap.org/?mlat=${spot.lat}&mlon=${spot.lng}#map=17/${spot.lat}/${spot.lng}" target="_blank" rel="noreferrer noopener">
            Directions
            <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 17 17 7M9 7h8v8" /></svg>
          </a>
        </div>
      </div>`;
  }

  function select(id) {
    selectedId = id;
    const spot = SPOTS.find((s) => s.id === id) || null;
    $$(".map__pin", pinsWrap).forEach((pin) =>
      pin.classList.toggle("is-on", pin.dataset.id === id),
    );
    $$(".spot-item", listWrap).forEach((item) =>
      item.setAttribute("aria-pressed", String(item.dataset.id === id)),
    );
    renderCard(spot);
  }

  function renderPins() {
    pinsWrap.innerHTML = "";
    SPOTS.forEach((spot) => {
      const pin = el("button", "map__pin");
      pin.type = "button";
      pin.dataset.id = spot.id;
      pin.setAttribute("aria-pressed", "false");
      pin.setAttribute("aria-label", `${spot.name} — ${spot.best}`);
      pin.appendChild(el("span", "map__pin__label", `${spot.name} · ${spot.best}`));
      pin.addEventListener("click", () => select(spot.id));
      pinsWrap.appendChild(pin);
    });
    layoutPins();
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

  if (pinsWrap) {
    // Start on the crop that matches the frame: phones get the portrait box so
    // the west end of the city (and Belém's pin) is never cropped away.
    const atlasImg = document.getElementById("atlas-img");
    if (atlasImg && !atlasImg.currentSrc.endsWith(map.src.split("/").pop())) {
      atlasImg.src = map.src;
      atlasImg.width = map.w;
      atlasImg.height = map.h;
    }
    renderPins();
    renderList();
    select(SPOTS[0].id);
    if ("ResizeObserver" in window) new ResizeObserver(layoutPins).observe(atlas);
    window.addEventListener("resize", layoutPins);

    // Swap to the crop that matches the frame, then re-place the pins against
    // its bounds.
    const syncMap = () => {
      const next = TALL.matches ? MAPS.tall : MAPS.wide;
      if (next === map) return;
      map = next;
      const img = document.getElementById("atlas-img");
      if (img) {
        img.src = map.src;
        img.width = map.w;
        img.height = map.h;
      }
      layoutPins();
    };
    if (TALL.addEventListener) TALL.addEventListener("change", syncMap);
    else if (TALL.addListener) TALL.addListener(syncMap);
    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(layoutPins);
    }
  }

  /* ── photographs ──────────────────────────────────────────── */
  const GALLERY = [
    { id: "graca-rooftops", img: "assets/img/spot-graca.jpg", alt: "Red rooftops and the river from the Graça ledge at sunrise", name: "Graça", meta: "Golden hour" },
    { id: "santa-luzia", img: "assets/img/spot-luzia.jpg", alt: "Azulejo tiled terrace with bougainvillea in morning light", name: "Santa Luzia", meta: "Morning light" },
    { id: "tram-28", img: "assets/img/spot-tram.jpg", alt: "A yellow tram climbing a steep cobbled street", name: "Tram 28", meta: "Golden hour" },
    { id: "belem-tower", img: "assets/img/spot-belem.jpg", alt: "Belém Tower silhouetted at sunset over reflective sand", name: "Belém", meta: "Sunset" },
    { id: "pink-street", img: "assets/img/spot-pink.jpg", alt: "Pink Street glowing with neon after rain", name: "Pink Street", meta: "Night" },
    { id: "praca-comercio", img: "assets/img/spot-comercio.jpg", alt: "Praça do Comércio arch at blue hour", name: "Comércio", meta: "Blue hour" },
    { id: "lx-factory", img: "assets/img/spot-lx.jpg", alt: "Street art murals in the LX Factory courtyard", name: "LX Factory", meta: "Afternoon" },
    { id: "senhora-monte", img: "assets/img/hero.jpg", alt: "The Lisbon skyline at golden hour from Senhora do Monte", name: "Senhora do Monte", meta: "Golden hour" },
  ];

  const gallery = $("#gallery");
  if (gallery) {
    GALLERY.forEach((item, index) => {
      const btn = el("button", "frame");
      btn.type = "button";
      btn.dataset.id = item.id;
      btn.innerHTML = `
        <span class="frame__media reveal-img"><img src="${item.img}" alt="${item.alt}" loading="lazy" /></span>
        <span class="frame__cap">
          <span class="frame__num">${String(index + 1).padStart(2, "0")}</span>
          <span class="frame__name">${item.name}</span>
          <span class="frame__meta">${item.meta}</span>
          <span class="frame__open">Find on map <span aria-hidden="true">→</span></span>
        </span>`;
      btn.setAttribute("aria-label", `${item.name}, ${item.meta} — show on the map`);
      btn.addEventListener("click", () => {
        select(item.id);
        $("#map").scrollIntoView({ behavior: "smooth", block: "start" });
      });
      gallery.appendChild(btn);
    });
  }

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
  const sizeOut = $("#release-size");
  const dateOut = $("#release-date");
  const shaOut = $("#release-sha");
  const hashUnix = $("#release-hash-unix");
  const hashWin = $("#release-hash-win");
  const notesOut = $("#release-notes");
  const notesBody = $("#release-notes-body");

  const megabytes = (bytes) =>
    bytes ? `${Math.round(bytes / 1048576)} MB` : "";

  /* Renders the part of the release body above "Install": headings and
     bullets only. Text nodes are created, never injected as HTML. */
  const renderNotes = (body) => {
    if (!notesBody || !body) return false;
    const text = String(body);
    const cut = text.indexOf("## Install");
    const lines = (cut === -1 ? text : text.slice(0, cut)).split("\n");

    let list = null;
    let added = 0;
    for (const raw of lines) {
      const line = raw.replace(/\*\*/g, "").replace(/`/g, "").trim();
      if (!line) {
        list = null;
        continue;
      }
      /* Generated release bodies contain only this compare link. It is not
         "what changed", so it must not count as content. */
      if (/^full changelog\b/i.test(line)) continue;
      const heading = line.match(/^#{2,4}\s+(.*)$/);
      if (heading) {
        const h = document.createElement("h4");
        h.textContent = heading[1];
        notesBody.appendChild(h);
        list = null;
        added += 1;
        continue;
      }
      const bullet = line.match(/^[-*]\s+(.*)$/);
      if (bullet) {
        if (!list) {
          list = document.createElement("ul");
          notesBody.appendChild(list);
        }
        const item = document.createElement("li");
        item.textContent = bullet[1];
        list.appendChild(item);
        added += 1;
        continue;
      }
      const para = document.createElement("p");
      para.textContent = line;
      notesBody.appendChild(para);
      list = null;
      added += 1;
    }
    return added > 0;
  };

  fetch(`https://api.github.com/repos/${REPO}/releases/latest`)
    .then((res) => (res.ok ? res.json() : null))
    .then((release) => {
      if (!release || !release.tag_name) return;
      if (tag) tag.textContent = release.tag_name;
      const apk = (release.assets || []).find((asset) => asset.name.endsWith(".apk"));
      if (apk) {
        if (primary) primary.href = apk.browser_download_url;
        if (sizeOut && apk.size) sizeOut.textContent = megabytes(apk.size);
        if (hashUnix) hashUnix.textContent = `sha256sum ${apk.name}`;
        if (hashWin)
          hashWin.textContent = `Get-FileHash ${apk.name} -Algorithm SHA256`;
        const digest = String(apk.digest || "").replace(/^sha256:/i, "");
        if (shaOut && /^[0-9a-f]{64}$/i.test(digest)) shaOut.textContent = digest.toLowerCase();
      }
      if (dateOut && release.published_at) {
        dateOut.textContent = new Date(release.published_at).toLocaleDateString(
          "en-GB",
          { month: "long", year: "numeric" },
        );
      }
      if (notesOut && renderNotes(release.body)) notesOut.hidden = false;
    })
    .catch(() => {
      /* offline or rate-limited: the static link to /releases/latest still works */
    });

  /* ── scroll reveal (runs after all dynamic render) ─────────── */
  if ("IntersectionObserver" in window) {
    const revealObs = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          entry.target.classList.add("is-in");
          revealObs.unobserve(entry.target);
        });
      },
      { rootMargin: "0px 0px -10% 0px", threshold: 0.12 },
    );
    $$(".reveal, .reveal-img").forEach((node) => revealObs.observe(node));
  } else {
    $$(".reveal, .reveal-img").forEach((node) => node.classList.add("is-in"));
  }
})();
