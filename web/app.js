// 掌中生态瓶 Pocket Terrarium — Minimalist Homepage Interactions
(function () {
  const VIDEOS = {
    social: {
      src: "assets/social_reel.mp4?v=103",
      poster: "assets/poster.png?v=103",
      downloadName: "PocketTerrarium-奶龙社媒短视频-1080p.mp4",
      downloadLabel: "保存社媒原片 MP4",
    },
    promo: {
      src: "assets/promo.mp4?v=103",
      poster: "assets/poster.png?v=103",
      downloadName: "PocketTerrarium-完整实机宣传片.mp4",
      downloadLabel: "保存完整宣传片 MP4",
    },
  };

  const root = document.documentElement;
  const moodBtn = document.getElementById("mood-toggle");
  const iconSun = document.getElementById("icon-sun");
  const iconMoon = document.getElementById("icon-moon");

  const video = document.getElementById("hero-video");
  const tabs = Array.from(document.querySelectorAll(".showcase-tab"));
  const playToggle = document.getElementById("play-toggle");
  const playIcon = document.getElementById("play-icon");
  const pauseIcon = document.getElementById("pause-icon");
  const progressWrap = document.getElementById("video-progress-wrap");
  const progressFill = document.getElementById("video-progress-fill");
  const soundToggle = document.getElementById("sound-toggle");
  const soundLabel = document.getElementById("sound-label");
  const soundWave = document.getElementById("sound-wave");
  const downloadLink = document.getElementById("video-download-link");
  const downloadLabel = document.getElementById("video-download-label");
  const fullscreenToggle = document.getElementById("fullscreen-toggle");

  // 1. 晴昼 / 星夜 Toggle
  let isNight = false;
  if (moodBtn) {
    moodBtn.addEventListener("click", () => {
      isNight = !isNight;
      root.classList.toggle("dark", isNight);
      moodBtn.setAttribute("aria-pressed", String(isNight));
      iconSun?.classList.toggle("is-hidden", isNight);
      iconMoon?.classList.toggle("is-hidden", !isNight);
    });
  }

  // 2. Dual Video Switcher (小红书/抖音短视频 20s vs 完整实机演示 26s)
  const syncVideoUI = () => {
    if (!video) return;
    const playing = !video.paused && !video.ended;
    playIcon?.classList.toggle("is-hidden", playing);
    pauseIcon?.classList.toggle("is-hidden", !playing);
    playToggle?.classList.toggle("is-playing", playing);
    playToggle?.setAttribute("aria-label", playing ? "暂停视频" : "播放视频");

    if (soundLabel) soundLabel.textContent = video.muted ? "开启原声" : "原声播放中";
    if (soundWave) soundWave.style.opacity = video.muted ? "0.25" : "1";
  };

  const togglePlay = () => {
    if (!video) return;
    if (video.paused) video.play().catch(() => {});
    else video.pause();
    syncVideoUI();
  };

  playToggle?.addEventListener("click", togglePlay);
  video?.addEventListener("click", togglePlay);

  soundToggle?.addEventListener("click", () => {
    if (!video) return;
    video.muted = !video.muted;
    if (!video.muted && video.paused) video.play().catch(() => {});
    syncVideoUI();
  });

  fullscreenToggle?.addEventListener("click", () => {
    if (!video) return;
    if (video.requestFullscreen) video.requestFullscreen();
    else if (video.webkitEnterFullscreen) video.webkitEnterFullscreen();
  });

  progressWrap?.addEventListener("click", (e) => {
    if (!video || !video.duration) return;
    const rect = progressWrap.getBoundingClientRect();
    const ratio = Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width));
    video.currentTime = ratio * video.duration;
  });

  video?.addEventListener("timeupdate", () => {
    if (video.duration && progressFill) {
      progressFill.style.width = `${(video.currentTime / video.duration) * 100}%`;
    }
  });
  video?.addEventListener("play", syncVideoUI);
  video?.addEventListener("pause", syncVideoUI);

  tabs.forEach((tab) => {
    tab.addEventListener("click", () => {
      const key = tab.dataset.tab;
      const spec = VIDEOS[key];
      if (!spec || !video) return;

      tabs.forEach((t) => {
        const selected = t === tab;
        t.classList.toggle("is-active", selected);
        t.setAttribute("aria-selected", String(selected));
      });

      const wasMuted = video.muted;
      video.src = spec.src;
      video.poster = spec.poster;
      video.muted = wasMuted;
      video.currentTime = 0;
      video.play().catch(() => {});

      if (downloadLink) {
        downloadLink.href = spec.src;
        downloadLink.setAttribute("download", spec.downloadName);
      }
      if (downloadLabel) downloadLabel.textContent = spec.downloadLabel;
      if (progressFill) progressFill.style.width = "0%";
      syncVideoUI();
    });
  });

  syncVideoUI();

  // 2.5 Smart OS Detection for Hero Primary CTA & Recommended Platform Card
  const PLATFORM_DL = {
    windows: {
      href: "/download/PocketTerrarium-v1.0.6-Windows-x64.zip",
      filename: "PocketTerrarium-v1.0.6-Windows-x64.zip",
      label: "下载 Windows 桌宠 (v1.0.6 · 36 MB)",
    },
    macos: {
      href: "/download/PocketTerrarium-v1.0.6-macOS-Universal.zip",
      filename: "PocketTerrarium-v1.0.6-macOS-Universal.zip",
      label: "下载 macOS 桌宠 (v1.0.6 · 57 MB)",
    },
    android: {
      href: "/download/PocketTerrarium-v1.0.6.apk",
      filename: "PocketTerrarium-v1.0.6.apk",
      label: "下载安卓 APK (v1.0.6 · 78.5 MB)",
    },
  };

  const ua = navigator.userAgent || "";
  const plat = (navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || "";
  let detectedOs = "windows";
  if (/Android/i.test(ua)) detectedOs = "android";
  else if (/Mac|iPhone|iPad/i.test(plat) || /Macintosh/i.test(ua)) detectedOs = "macos";
  else if (/Win/i.test(plat) || /Windows/i.test(ua)) detectedOs = "windows";

  const primaryDl = document.getElementById("hero-primary-dl");
  const primaryLbl = document.getElementById("hero-primary-label");
  const dlSpec = PLATFORM_DL[detectedOs];
  if (primaryDl && primaryLbl && dlSpec) {
    primaryDl.href = dlSpec.href;
    primaryDl.setAttribute("download", dlSpec.filename);
    primaryLbl.textContent = dlSpec.label;
  }
  document.querySelectorAll("[data-os]").forEach((el) => {
    el.classList.toggle("is-current", el.dataset.os === detectedOs);
  });
  document.querySelectorAll("[data-platform-card]").forEach((el) => {
    el.classList.toggle("is-recommended", el.dataset.platformCard === detectedOs);
  });

  // 3. Minimal Lightbox for 3 Real Screenshots
  const lb = document.getElementById("lightbox");
  const lbImg = document.getElementById("lightbox-img");
  const lbCap = document.getElementById("lightbox-caption");
  const lbClose = document.getElementById("lightbox-close");

  const openLightbox = (src, caption) => {
    if (!lb || !lbImg) return;
    lbImg.src = src;
    if (lbCap) lbCap.textContent = caption || "";
    lb.hidden = false;
  };

  const closeLightbox = () => {
    if (!lb || !lbImg) return;
    lb.hidden = true;
    lbImg.src = "";
  };

  document.addEventListener("click", (e) => {
    const trigger = e.target.closest("[data-lightbox]");
    if (trigger) {
      openLightbox(trigger.dataset.lightbox, trigger.dataset.caption || "");
    }
  });

  lbClose?.addEventListener("click", closeLightbox);
  lb?.addEventListener("click", (e) => {
    if (e.target === lb) closeLightbox();
  });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && lb && !lb.hidden) closeLightbox();
  });
})();
