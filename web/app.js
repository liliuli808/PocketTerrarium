// 掌中生态瓶 Pocket Terrarium — 首页交互逻辑（宣传片章节控制 / 12种动物性格展示 / 三层探索 / 昼夜氛围粒子）

const ANIMALS = [
  {
    id: "cat",
    name: "打盹小橘猫",
    short: "橘猫",
    rarity: "SR · 地表层",
    icon: "assets/icons/clay_item_cat.svg",
    tagline: "会在篝火边蜷缩烤暖、伸大懒腰，还会与路过的小动物互蹭打招呼。",
    gait: "轻盈猫步巡逻邻格草地，偶尔团身趴低打盹呼噜，再前趴拱背伸一个大懒腰。",
    prop: "发现邻格篝火或灯笼会自动走过去趴下烤火取暖；靠近花朵轻嗅；遇见小伙伴面对面轻蹦冒爱心。",
    pet: "轻点或投喂脆脆小鱼干，会原地惊喜起跳蹭蹭、发出满足呼噜声并飘出爱心粒子。"
  },
  {
    id: "frog",
    name: "荷叶小青蛙",
    short: "青蛙",
    rarity: "R · 地表层",
    icon: "assets/icons/clay_item_frog.svg",
    tagline: "蓄力下蹲、抛物线大跳，偏爱在水洼与大湖之间跳来跳去嬉水。",
    gait: "明显鼓腮呼吸 + 蓄力压扁起跳 + 空中伸展与落地回弹，在草地与水洼邻格之间自由蛙跳。",
    prop: "跳到水洼/林间大湖/温泉边开心拍水花轻蹦，水面会泛起一圈圈清澈涟漪。",
    pet: "轻点触发欢乐三连跳 + 360° 庆祝转圈，伴随清脆呱呱声与水花特效。"
  },
  {
    id: "blue_butterfly",
    name: "蓝翼幻蝶",
    short: "蓝蝶",
    rarity: "R · 地表层",
    icon: "assets/icons/clay_item_blue_butterfly.svg",
    tagline: "在花田上空划出优雅 8 字形轨迹，会主动飞到花冠上方悬停采蜜。",
    gait: "大范围 3D 8 字形优雅飞舞，高频扑翼且过弯自然侧倾，偶尔轻落歇息再起飞。",
    prop: "自动寻找邻格樱粉花、星光玫瑰或薰衣草，飞到花冠正上方俯身采蜜，花朵摇曳飘落花瓣与星光花粉。",
    pet: "轻点会沿着发光螺旋线高高飞起一圈，响起柔和竖琴微光音效。"
  },
  {
    id: "capybara",
    name: "泡汤水豚",
    short: "水豚",
    rarity: "SSR · 地表层",
    icon: "assets/icons/clay_item_capybara.svg",
    tagline: "头顶稳稳顶着小橘子，慢悠悠踱步并随时进入佛系摇晃打盹状态。",
    gait: "淡定慢踱步，偶尔微仰头惬意左右摇晃打盹，享受毫无压力的泡汤时光。",
    prop: "靠近温泉石浴池或水洼时会舒服晃脑泡汤，水面升起软绵绵的温暖白雾。",
    pet: "轻抚或喂甜浆果会开心地左右摇摆跳舞，全瓶露珠产出 +25% 光环加持。"
  },
  {
    id: "squirrel",
    name: "松果小松鼠",
    short: "松鼠",
    rarity: "R · 地表层",
    icon: "assets/icons/clay_item_squirrel.svg",
    tagline: "全瓶最活跃的小探险家，最爱窜到松树脚下扒拉树干找松果！",
    gait: "敏捷连蹦窜跳巡逻，停下时立起身子抱松果高频啃啃啃，警觉张望四周。",
    prop: "看到邻格松树、樱花树或精灵树屋立刻冲过去扒拉树干，树冠轻轻晃落一阵新鲜落叶。",
    pet: "轻点会兴奋地原地翻身转圈，发出吱吱萌叫。"
  },
  {
    id: "hedgehog",
    name: "背果小刺猬",
    short: "刺猬",
    rarity: "SR · 地表层",
    icon: "assets/icons/clay_item_hedgehog.svg",
    tagline: "企鹅式左右摇摆小碎步巡逻，还会自动帮你收取周围露珠泡泡。",
    gait: "胖嘟嘟左右摇摆小碎步，停下时鼻尖贴地嗅嗅抖动，萌感十足。",
    prop: "会走到森林小邮筒、木屋门前或花丛旁嗅嗅张望，遇到松鼠、橘猫还会互打招呼。",
    pet: "轻点后团身弹跳翻个圆圈，背上的小红果跟着晃呀晃。"
  },
  {
    id: "snail",
    name: "迷路小蜗牛",
    short: "蜗牛",
    rarity: "N · 地表层",
    icon: "assets/icons/clay_item_snail.svg",
    tagline: "真正一伸一缩蠕动前行的粘土小蜗牛，悠闲探着触角逛花田。",
    gait: "标志性一伸一缩蠕动步态，偶尔停下昂首左右慢探触角打量周围。",
    prop: "偏爱爬到荧光苔藓菇与四叶草旁好奇轻戳，看蘑菇晃出淡淡蓝绿孢子。",
    pet: "轻点会害羞地缩壳一压，随即探出头左右摇晃打招呼。"
  },
  {
    id: "ladybug",
    name: "胖嘟嘟瓢虫",
    short: "瓢虫",
    rarity: "N · 地表层",
    icon: "assets/icons/clay_item_ladybug.svg",
    tagline: "嗒嗒快跑两步，还会原地振翅预热后短距起飞盘旋一圈降落！",
    gait: "清脆快步小跑与短距盘旋起飞交替，落地阴影同步缩放。",
    prop: "偏爱靠近雏菊、红花与铃兰草轻嗅花香，顺便为邻格幼苗提供成长加速光环。",
    pet: "轻点立即振翅起飞绕一个小圆圈优雅落回原位。"
  },
  {
    id: "sparrow",
    name: "白绒小麻雀",
    short: "麻雀",
    rarity: "N · 地表层",
    icon: "assets/icons/clay_item_sparrow.svg",
    tagline: "小碎步连跳、快速低头啄食 3 下、歪头打量，活脱脱一只林间胖团子。",
    gait: "经典多段小碎跳 + 停下清脆前倾啄食 + 机警歪头张望。",
    prop: "喜欢跳到原木栅栏、木屋檐下与松树旁敲敲张望、仰看树冠。",
    pet: "轻点欢快扑腾连跳，响起清脆啾啾鸟鸣与星羽粒子。"
  },
  {
    id: "aurora_deer",
    name: "极光小灵鹿",
    short: "灵鹿",
    rarity: "SSR · 地表层",
    icon: "assets/icons/clay_item_aurora_deer.svg",
    tagline: "森林中的传说守护者，优雅踏步轻跃，让全瓶植物成长速度 +50%。",
    gait: "从容高贵的林间轻跃漫步，停下时优雅昂首仰望天空微光。",
    prop: "偏爱走到清澈水边低头饮水，或立在樱花树与星光玫瑰旁轻蹭仰望。",
    pet: "轻抚会优雅昂首轻跃，洒出极光星点与清灵竖琴声。"
  },
  {
    id: "mole",
    name: "戴帽小鼹鼠",
    short: "鼹鼠",
    rarity: "SR · 地下层",
    icon: "assets/icons/clay_item_mole.svg",
    tagline: "住在地下剖面层的树根暖洞里，会钻进土里只露矿工帽再突然弹出来！",
    gait: "在地下层扭身钻洞躲藏 → 咻地弹射探头抖掉泥土 → 左右东张西望。",
    prop: "会转头端详邻格发光地心紫水晶、赞叹晃帽，或凑近地下暗泉轻饮。",
    pet: "轻点立刻惊喜蹿出高跳，发出萌萌吱吱声。"
  },
  {
    id: "star_owl",
    name: "摘星猫头鹰",
    short: "猫头鹰",
    rarity: "SSR · 云端层",
    icon: "assets/icons/clay_item_star_owl.svg",
    tagline: "栖息在云端浮空星石上，会做标志性 180° 歪头杀并起飞盘旋滑翔。",
    gait: "云端 180° 好奇歪头杀 + 定时张翼离地绕星石盘旋一圈稳稳降落。",
    prop: "会从星石轻掠邻格软绵细雨云与迷你热气球，轻推玩耍并洒下星羽。",
    pet: "轻点展翅腾空旋转 360°，发出温柔咕咕声，雨夜全瓶产泡 +50%。"
  }
];

const LAYERS = {
  sky: {
    pill: "云端树冠层 (L+1) · Lv.5 或 18,000 露珠解锁",
    title: "高挑玻璃穹顶中的 7 个浮空云位",
    desc: "悬浮在森林树冠之上的梦境云层。软绵细雨云会定时向正下方地表洒下晶莹水滴并加速幼苗成长；迷你热气球定时空投巨额金色露珠泡泡；浮空星石叠加全瓶暴击率，并吸引摘星猫头鹰落脚。",
    shot: "assets/scene_night.png",
    caption: "云端树冠与星空微雨全景",
    items: [
      { icon: "assets/icons/clay_item_floating_cloud.svg", name: "软绵细雨云 · 向下洒雨催熟" },
      { icon: "assets/icons/clay_item_mini_balloon.svg", name: "迷你热气球 · 金色空投泡泡" },
      { icon: "assets/icons/clay_item_sky_island.svg", name: "浮空星石 · 全局暴击 +15%" },
      { icon: "assets/icons/clay_item_star_owl.svg", name: "摘星猫头鹰 · 雨夜全瓶 +50%" }
    ]
  },
  surface: {
    pill: "地表主层 (L0) · 19 → 37 → 61 格螺旋破雾扩建",
    title: "连绵草坡、动态瀑布与三格合体奇观",
    desc: "在暖泥土或山石上重复点击可堆高 0~3 层立体山坡，高处放水自动流淌动态小瀑布并持续润湿下游。3 棵成熟松树自动合体发光精灵树屋，3 格同海拔水洼融合成带木拱桥的林间大湖，12 种地表小动物自由穿梭互动。",
    shot: "assets/poster.png",
    caption: "地表主层 37 格丰茂全景",
    items: [
      { icon: "assets/icons/clay_item_spirit_treehouse.svg", name: "精灵树屋 · 三松合体奇观" },
      { icon: "assets/icons/clay_item_forest_lake.svg", name: "林间大湖 · 三水合体木桥" },
      { icon: "assets/icons/clay_item_star_rose.svg", name: "星光玫瑰王 · 湿润杂交进化" },
      { icon: "assets/icons/clay_item_onsen_pool.svg", name: "温泉浴池 · 动物光环 +35%" }
    ]
  },
  under: {
    pill: "地下剖面层 (L-1) · Lv.3 或 3,500 露珠解锁",
    title: "贴合玻璃内壁的微光洞穴剖面美学",
    desc: "不做浮空方块，而是紧贴瓶底玻璃内壁的圆弧形温暖泥土剖面。地下暗泉让正上方地表永驻 100% 湿润并加速成长；发光紫水晶提升上方生态反应活力 +25% 与离线存量；树根暖洞在松树下方引来戴矿工帽的小鼹鼠。",
    shot: "assets/screens/01_hud_main.png",
    caption: "生态瓶主体与玻璃剖面底部结构",
    items: [
      { icon: "assets/icons/clay_item_underground_spring.svg", name: "地下暗泉 · 正上方永驻湿润" },
      { icon: "assets/icons/clay_item_glow_crystal.svg", name: "地心紫水晶 · 反应活力 +25%" },
      { icon: "assets/icons/clay_item_root_burrow.svg", name: "树根暖洞 · 地下产泡加成" },
      { icon: "assets/icons/clay_item_mole.svg", name: "戴帽小鼹鼠 · 离线收益 +20%" }
    ]
  }
};

// ---- 1. Video Player & Chapter Controls ----
function initVideoPlayer() {
  const video = document.getElementById("promoVideo");
  const btnPlay = document.getElementById("btnPlayPause");
  const btnMute = document.getElementById("btnMute");
  const btnFull = document.getElementById("btnFullscreen");
  const heroSoundBtn = document.getElementById("heroPlaySoundBtn");
  const progressWrap = document.getElementById("vidProgressWrap");
  const progressFill = document.getElementById("vidProgressFill");
  const chapterPills = Array.from(document.querySelectorAll(".chapter-pill"));
  if (!video) return;

  const syncButtons = () => {
    btnPlay.textContent = video.paused ? "播放" : "暂停";
    btnMute.textContent = video.muted ? "静音中" : "原声开";
  };

  btnPlay.addEventListener("click", () => {
    if (video.paused) video.play().catch(() => {});
    else video.pause();
    syncButtons();
  });

  btnMute.addEventListener("click", () => {
    video.muted = !video.muted;
    if (!video.muted && video.paused) video.play().catch(() => {});
    syncButtons();
  });

  heroSoundBtn.addEventListener("click", () => {
    video.currentTime = 0;
    video.muted = false;
    video.play().catch(() => {});
    syncButtons();
    video.scrollIntoView({ behavior: "smooth", block: "center" });
  });

  btnFull.addEventListener("click", () => {
    if (video.requestFullscreen) video.requestFullscreen();
    else if (video.webkitEnterFullscreen) video.webkitEnterFullscreen();
  });

  progressWrap.addEventListener("click", (e) => {
    const rect = progressWrap.getBoundingClientRect();
    const ratio = Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width));
    if (video.duration) video.currentTime = ratio * video.duration;
  });

  chapterPills.forEach((pill) => {
    pill.addEventListener("click", () => {
      const sec = parseFloat(pill.dataset.seek || "0");
      video.currentTime = sec;
      if (video.paused) video.play().catch(() => {});
      syncButtons();
      chapterPills.forEach((p) => p.classList.remove("active"));
      pill.classList.add("active");
    });
  });

  video.addEventListener("timeupdate", () => {
    if (video.duration) {
      progressFill.style.width = `${(video.currentTime / video.duration) * 100}%`;
    }
    let activeIdx = 0;
    chapterPills.forEach((pill, i) => {
      if (video.currentTime >= parseFloat(pill.dataset.seek || "0") - 0.1) activeIdx = i;
    });
    chapterPills.forEach((pill, i) => pill.classList.toggle("active", i === activeIdx));
  });

  video.addEventListener("play", syncButtons);
  video.addEventListener("pause", syncButtons);
  syncButtons();
}

// ---- 2. Interactive Animals Showcase ----
function initAnimals() {
  const grid = document.getElementById("animalGrid");
  const spotIcon = document.getElementById("spotIcon");
  const spotRing = spotIcon?.parentElement;
  const spotRarity = document.getElementById("spotRarity");
  const spotName = document.getElementById("spotName");
  const spotTagline = document.getElementById("spotTagline");
  const spotGait = document.getElementById("spotGait");
  const spotProp = document.getElementById("spotProp");
  const spotPet = document.getElementById("spotPet");
  if (!grid) return;

  const selectAnimal = (animal, cardEl) => {
    grid.querySelectorAll(".animal-card").forEach((c) => {
      c.classList.remove("active");
      c.setAttribute("aria-selected", "false");
    });
    cardEl.classList.add("active");
    cardEl.setAttribute("aria-selected", "true");

    spotIcon.src = animal.icon;
    spotIcon.alt = animal.name;
    spotRarity.textContent = animal.rarity;
    spotName.textContent = animal.name;
    spotTagline.textContent = animal.tagline;
    spotGait.textContent = animal.gait;
    spotProp.textContent = animal.prop;
    spotPet.textContent = animal.pet;

    if (spotRing) {
      spotRing.classList.remove("pop");
      void spotRing.offsetWidth;
      spotRing.classList.add("pop");
    }
  };

  ANIMALS.forEach((a, idx) => {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "animal-card" + (idx === 0 ? " active" : "");
    btn.setAttribute("role", "option");
    btn.setAttribute("aria-selected", idx === 0 ? "true" : "false");
    btn.innerHTML = `<img src="${a.icon}" alt="${a.name}" loading="lazy" /><strong>${a.short}</strong><span>${a.rarity.split(" · ")[0]}</span>`;
    btn.addEventListener("click", () => selectAnimal(a, btn));
    grid.appendChild(btn);
  });
}

// ---- 3. 3-Layer Diorama Tabs ----
function initLayers() {
  const tabs = Array.from(document.querySelectorAll(".layer-tab"));
  const pill = document.getElementById("layerPill");
  const title = document.getElementById("layerTitle");
  const desc = document.getElementById("layerDesc");
  const itemsWrap = document.getElementById("layerItems");
  const shot = document.getElementById("layerShot");
  if (!tabs.length) return;

  const renderLayer = (key) => {
    const data = LAYERS[key];
    if (!data) return;
    pill.textContent = data.pill;
    title.textContent = data.title;
    desc.textContent = data.desc;
    shot.src = data.shot;
    shot.dataset.lightbox = data.shot;
    shot.dataset.caption = data.caption;
    itemsWrap.innerHTML = data.items
      .map((it) => `<span class="layer-item-chip"><img src="${it.icon}" alt="" /><span>${it.name}</span></span>`)
      .join("");
  };

  tabs.forEach((tab) => {
    tab.addEventListener("click", () => {
      tabs.forEach((t) => {
        t.classList.remove("active");
        t.setAttribute("aria-selected", "false");
      });
      tab.classList.add("active");
      tab.setAttribute("aria-selected", "true");
      renderLayer(tab.dataset.layer);
    });
  });
  renderLayer("surface");
}

// ---- 4. Lightbox ----
function initLightbox() {
  const lb = document.getElementById("lightbox");
  const lbImg = document.getElementById("lightboxImg");
  const lbCap = document.getElementById("lightboxCaption");
  const lbClose = document.getElementById("lightboxClose");
  if (!lb) return;

  const open = (src, caption) => {
    lbImg.src = src;
    lbCap.textContent = caption || "";
    lb.hidden = false;
  };
  const close = () => {
    lb.hidden = true;
    lbImg.src = "";
  };

  document.addEventListener("click", (e) => {
    const target = e.target.closest("[data-lightbox]");
    if (target) {
      open(target.dataset.lightbox, target.dataset.caption || "");
    }
  });
  lbClose.addEventListener("click", close);
  lb.addEventListener("click", (e) => {
    if (e.target === lb) close();
  });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && !lb.hidden) close();
  });
}

// ---- 5. Mood Switcher + Ambient Seasonal Particle Canvas ----
function initMoodAndParticles() {
  const buttons = Array.from(document.querySelectorAll(".mood-btn"));
  const canvas = document.getElementById("ambientCanvas");
  const ctx = canvas?.getContext("2d");
  let currentMood = "sunny";
  let particles = [];

  const resize = () => {
    if (!canvas) return;
    canvas.width = window.innerWidth;
    canvas.height = window.innerHeight;
  };

  const resetParticles = () => {
    const count = currentMood === "night" ? 42 : 26;
    particles = Array.from({ length: count }, () => ({
      x: Math.random() * window.innerWidth,
      y: Math.random() * window.innerHeight,
      r: 2 + Math.random() * 4.5,
      vx: (Math.random() - 0.5) * 0.45,
      vy: currentMood === "sunset" ? 0.5 + Math.random() * 0.7 : currentMood === "night" ? -0.15 + Math.random() * 0.3 : -0.25 - Math.random() * 0.3,
      phase: Math.random() * Math.PI * 2
    }));
  };

  const setMood = (mood) => {
    currentMood = mood;
    document.documentElement.setAttribute("data-mood", mood);
    buttons.forEach((b) => b.classList.toggle("active", b.dataset.moodSet === mood));
    resetParticles();
  };

  buttons.forEach((btn) => btn.addEventListener("click", () => setMood(btn.dataset.moodSet)));

  if (canvas && ctx) {
    resize();
    resetParticles();
    window.addEventListener("resize", resize);
    const loop = (ts) => {
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      const t = ts * 0.001;
      for (const p of particles) {
        p.x += p.vx + Math.sin(t + p.phase) * (currentMood === "sunset" ? 0.55 : 0.2);
        p.y += p.vy;
        if (p.y < -12) p.y = canvas.height + 12;
        if (p.y > canvas.height + 12) p.y = -12;
        if (p.x < -12) p.x = canvas.width + 12;
        if (p.x > canvas.width + 12) p.x = -12;

        ctx.save();
        if (currentMood === "sunny") {
          ctx.fillStyle = `rgba(246, 212, 136, ${0.22 + 0.16 * Math.sin(t * 2 + p.phase)})`;
          ctx.beginPath();
          ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
          ctx.fill();
        } else if (currentMood === "sunset") {
          ctx.translate(p.x, p.y);
          ctx.rotate(t * 0.8 + p.phase);
          ctx.fillStyle = "rgba(245, 169, 188, 0.52)";
          ctx.beginPath();
          ctx.ellipse(0, 0, p.r * 1.4, p.r * 0.72, 0, 0, Math.PI * 2);
          ctx.fill();
        } else {
          const glow = 0.3 + 0.55 * Math.abs(Math.sin(t * 1.8 + p.phase));
          ctx.fillStyle = `rgba(255, 232, 148, ${glow})`;
          ctx.beginPath();
          ctx.arc(p.x, p.y, p.r * 0.7, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.restore();
      }
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
  }
}

document.addEventListener("DOMContentLoaded", () => {
  initVideoPlayer();
  initAnimals();
  initLayers();
  initLightbox();
  initMoodAndParticles();
});
