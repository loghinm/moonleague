import * as engine from "./engine/moonleague_bridge.js";

const I18N = {
  zh: {
    badgeZeroBackend: "纯前端 · 零后端",
    tagline: "纯 MoonBit 赛程引擎实时驱动 · 内置 SVG 渲染与零 panic 边界守卫",
    themeDark: "暗色",
    themeLight: "亮色",
    presetsTitle: "精选示例赛程",
    presetsHint: "点击即载入，全流程在浏览器本地运行",
    resetTriggered: "已触发 Reset 加赛",
    simNext: "模拟下一场",
    simAll: "一键跑完全程",
    resetBtn: "重置",
    svgTitle: "MoonBit 实时 SVG 对阵树",
    mobileSvgHint: "左右滑动浏览对阵树，或使用缩放按钮调整大小",
    zoomFit: "适配",
    downloadSvg: "下载 SVG",
    standingsTitle: "实时积分榜",
    groupStandingsTitle: "小组赛积分榜与晋级线",
    matchesTitle: "互动赛程录入台",
    matchesHint: "点选快捷比分即时更新 SVG；也可手动输入非法比分（如 BO3 填 3-0）实测零 panic 边界拦截",
    filterPlayable: "待进行",
    filterAll: "全部",
    filterDecided: "已完赛",
    builderTitle: "自定义创建新赛事（含 XSS 安全转义实测）",
    expandHint: "展开 / 收起",
    fieldKind: "赛制类型",
    fieldTitle: "赛事标题",
    fieldBo: "常规局制",
    fieldFinalsBo: "总决赛局制",
    fieldGroupCount: "分组数量",
    fieldAdvance: "每组晋级数",
    fieldPlayoffFmt: "季后赛赛制",
    fieldSwissRounds: "瑞士轮轮数",
    fieldAllowReset: "允许双败总决赛 Reset 加赛",
    fieldDoubleLeg: "双循环（主客场）",
    fieldTeams: "参赛队伍（每行一队，按种子顺位排列）",
    fillXss: "填入 XSS 注入测试队名",
    createBtn: "生成赛事",
    exportTitle: "导出与严格 JSON v1 状态校验（Markdown / CSV / iCalendar / JSON / SVG）",
    copyBtn: "复制",
    downloadBtn: "下载文件",
    importJsonBtn: "校验并导入此 JSON",
    footerDesc: "纯 MoonBit 核心引擎编译为静态 ESM JS · 零外部依赖 · 零后端",
    kindLabels: {
      group_stage: "小组赛 → 季后赛",
      double_elim: "双败淘汰",
      single_elim: "单败淘汰",
      swiss: "瑞士轮",
      round_robin: "循环赛",
    },
    advancePlayoffs: "晋级季后赛（匈牙利防碰面）",
    pairNextSwiss: "配对下一轮（Dutch Slide）",
    swissToPlayoffs: "前 4 名晋级 SVG 季后赛",
    progress: "进度",
    playable: "待进行",
    champion: "冠军",
    runnerUp: "亚军",
    leader: "榜首",
    round: "轮次",
    submitScore: "录入",
    forfeitHome: "判主队弃权 FF",
    forfeitAway: "判客队弃权 FF",
    noMatchesFilter: "当前筛选条件下没有场次。",
    hintAdvancePlayoffs: "小组赛已全部完赛！点击上方绿色按钮「晋级季后赛」生成 SVG 对阵树。",
    hintPairNextSwiss: "本轮已全部完赛！点击上方按钮配对下一轮瑞士轮。",
    hintSwissToPlayoffs: "瑞士轮已全部完赛！点击上方按钮将前 4 名晋级 SVG 季后赛。",
    statusComplete: "已完赛",
    statusBye: "轮空 BYE",
    statusNotNeeded: "无需加赛",
    statusWaiting: "等待对手",
    copied: "已复制到剪贴板",
    imported: "JSON v1 严格校验通过，状态已载入",
    createdOk: "自定义赛事已生成",
    invalidIntegerScore: "请输入整数比分（例如 2 与 1；测试非法拦截可填 BO3 的 3 与 0）",
    svgUnavailable: "当前赛制（瑞士轮 / 循环赛）或未开打季后赛阶段暂无对阵树 SVG。",
  },
  en: {
    badgeZeroBackend: "Static · Zero Backend",
    tagline: "Powered by pure MoonBit compiled to ES Module JS · Live SVG & zero-panic guards",
    themeDark: "Dark",
    themeLight: "Light",
    presetsTitle: "Showcase Presets",
    presetsHint: "Instant local execution inside your browser",
    resetTriggered: "Bracket Reset Active",
    simNext: "Simulate Next",
    simAll: "Simulate All",
    resetBtn: "Reset",
    svgTitle: "Live MoonBit SVG Bracket",
    mobileSvgHint: "Swipe horizontally to pan or use zoom buttons",
    zoomFit: "Fit",
    downloadSvg: "Download SVG",
    standingsTitle: "Live Standings",
    groupStandingsTitle: "Group Standings & Qualification Cut",
    matchesTitle: "Interactive Match Desk",
    matchesHint: "Tap quick scores to update SVG live, or enter an invalid score (e.g. 3-0 in BO3) to trigger MoonBit LeagueError",
    filterPlayable: "Playable",
    filterAll: "All",
    filterDecided: "Decided",
    builderTitle: "Custom Tournament Builder (with XSS Escape Test)",
    expandHint: "Expand / Collapse",
    fieldKind: "Format",
    fieldTitle: "Tournament Title",
    fieldBo: "Series Format",
    fieldFinalsBo: "Finals Format",
    fieldGroupCount: "Groups",
    fieldAdvance: "Advance / Group",
    fieldPlayoffFmt: "Playoff Format",
    fieldSwissRounds: "Swiss Rounds",
    fieldAllowReset: "Enable Grand Final Reset",
    fieldDoubleLeg: "Double Round-Robin",
    fieldTeams: "Teams (one per line, seeded order)",
    fillXss: "Fill XSS Test Team Name",
    createBtn: "Create Tournament",
    exportTitle: "Export & Strict JSON v1 State Verification (Markdown / CSV / iCalendar / JSON / SVG)",
    copyBtn: "Copy",
    downloadBtn: "Download",
    importJsonBtn: "Validate & Import JSON",
    footerDesc: "Pure MoonBit engine compiled to static ESM JS · Zero dependencies · Zero backend",
    kindLabels: {
      group_stage: "Group → Playoffs",
      double_elim: "Double-Elim",
      single_elim: "Single-Elim",
      swiss: "Swiss-System",
      round_robin: "Round-Robin",
    },
    advancePlayoffs: "Advance to Playoffs (Hungarian)",
    pairNextSwiss: "Pair Next Round (Dutch Slide)",
    swissToPlayoffs: "Seed Top 4 to SVG Playoffs",
    progress: "Progress",
    playable: "Playable",
    champion: "Champion",
    runnerUp: "Runner-up",
    leader: "Leader",
    round: "Round",
    submitScore: "Record",
    forfeitHome: "FF Home",
    forfeitAway: "FF Away",
    noMatchesFilter: "No matches in this filter.",
    hintAdvancePlayoffs: "Group stage complete! Click the green Advance to Playoffs button above to generate the SVG bracket.",
    hintPairNextSwiss: "Current Swiss round complete! Click Pair Next Round above to continue.",
    hintSwissToPlayoffs: "Swiss stage complete! Click Seed Top 4 to SVG Playoffs above to launch the knockout bracket.",
    statusComplete: "Decided",
    statusBye: "BYE",
    statusNotNeeded: "Not Needed",
    statusWaiting: "Waiting",
    copied: "Copied to clipboard",
    imported: "Strict JSON v1 validated and loaded",
    createdOk: "Custom tournament created",
    invalidIntegerScore: "Please enter integer scores (e.g. 2 and 1, or 3 and 0 in BO3 to trigger LeagueError)",
    svgUnavailable: "No bracket SVG yet for this stage (Swiss / Round-Robin or Group Stage before playoffs).",
  },
};

const state = {
  lang: "zh",
  theme: "light",
  presets: [],
  activePresetId: "group_playoffs_8",
  view: null,
  matchFilter: "playable",
  exportTab: "markdown",
  zoomMode: "fit", // "fit" | "scale"
  zoomScale: 1,
  svgNaturalWidth: 960,
};

const $ = (id) => document.getElementById(id);

function t(key) {
  return I18N[state.lang][key] ?? key;
}

function callBridge(fnName, ...args) {
  try {
    const raw = engine[fnName](...args);
    const parsed = JSON.parse(raw);
    if (!parsed.ok) {
      showToast("error", `LeagueError: ${parsed.error}`);
      return null;
    }
    return parsed.data;
  } catch (err) {
    showToast("error", String(err));
    return null;
  }
}

let toastTimer = null;
function showToast(kind, message) {
  const bar = $("toast-bar");
  bar.className = `toast-bar ${kind}`;
  $("toast-badge").textContent = kind === "error" ? "GUARD" : kind === "success" ? "OK" : "INFO";
  $("toast-text").textContent = message;
  clearTimeout(toastTimer);
  if (kind !== "error") {
    toastTimer = setTimeout(() => bar.classList.add("hidden"), 3500);
  }
}

function hideToast() {
  $("toast-bar").classList.add("hidden");
}

function applyI18n() {
  document.documentElement.lang = state.lang === "zh" ? "zh-CN" : "en";
  $("btn-lang").textContent = state.lang === "zh" ? "EN" : "中文";
  $("theme-icon").textContent = state.theme === "dark" ? "☀️" : "🌙";
  $("theme-label").textContent = state.theme === "dark" ? t("themeLight") : t("themeDark");

  document.querySelectorAll("[data-i18n]").forEach((el) => {
    const key = el.getAttribute("data-i18n");
    if (key && I18N[state.lang][key]) {
      el.textContent = I18N[state.lang][key];
    }
  });
}

function renderPresets() {
  const container = $("preset-list");
  container.textContent = "";
  for (const p of state.presets) {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = `preset-card${state.activePresetId === p.id ? " active" : ""}`;
    btn.setAttribute("role", "tab");
    btn.setAttribute("aria-selected", String(state.activePresetId === p.id));

    const head = document.createElement("div");
    head.className = "preset-card-head";

    const title = document.createElement("span");
    title.className = "preset-card-title";
    title.textContent = state.lang === "zh" ? p.title_zh : p.title_en;

    const badge = document.createElement("span");
    badge.className = "pill pill-accent";
    badge.textContent = p.badge;

    head.append(title, badge);

    const desc = document.createElement("span");
    desc.className = "preset-card-desc";
    desc.textContent = state.lang === "zh" ? p.desc_zh : p.desc_en;

    btn.append(head, desc);
    btn.addEventListener("click", () => loadPreset(p.id));
    container.appendChild(btn);
  }
}

function setMatchFilter(filter) {
  state.matchFilter = filter;
  document.querySelectorAll("[data-filter]").forEach((btn) => {
    btn.classList.toggle("active", btn.getAttribute("data-filter") === filter);
  });
}

function loadPreset(presetId) {
  hideToast();
  const data = callBridge("load_preset_json", presetId, state.theme);
  if (!data) return;
  state.activePresetId = presetId;
  state.view = data;
  state.zoomMode = "fit";
  if (data.summary && data.summary.playable_count > 0) {
    setMatchFilter("playable");
  }
  renderAll();
}

function setTheme(nextTheme) {
  state.theme = nextTheme;
  document.documentElement.setAttribute("data-theme", nextTheme);
  applyI18n();
  if (state.view) {
    const refreshed = callBridge(
      "inspect_tournament_json",
      state.view.kind,
      state.view.state_json,
      state.theme,
      state.view.title
    );
    if (refreshed) {
      state.view = refreshed;
      renderAll();
    }
  }
}

function renderHero() {
  const v = state.view;
  if (!v) return;
  const s = v.summary;

  $("tourney-title").textContent = v.title;
  $("tourney-kind").textContent = I18N[state.lang].kindLabels[v.kind] || v.kind;
  $("reset-badge").classList.toggle("hidden", !s.reset_triggered);

  const statsRow = $("stats-row");
  statsRow.textContent = "";

  const addChip = (label, value, extraClass = "") => {
    const div = document.createElement("span");
    div.className = `stat-chip ${extraClass}`.trim();
    const strong = document.createElement("strong");
    strong.textContent = value;
    div.append(`${label}: `, strong);
    statsRow.appendChild(div);
  };

  addChip(t("progress"), `${s.decided_matches}/${s.total_matches}`);
  addChip(t("playable"), String(s.playable_count));

  if (v.kind === "swiss") {
    addChip(t("round"), `${s.current_round}/${s.total_rounds}`);
  }
  if (s.champion) {
    addChip(t("champion"), s.champion, "champ");
  } else if (s.leader) {
    addChip(t("leader"), s.leader);
  }
  if (s.runner_up) {
    addChip(t("runnerUp"), s.runner_up);
  }

  const canSim = !s.is_complete && (s.playable_count > 0 || s.can_advance_playoffs || s.can_pair_next);
  $("btn-sim-next").disabled = !canSim;
  $("btn-sim-all").disabled = !canSim;

  const stageBtn = $("btn-stage-action");
  stageBtn.classList.add("hidden");
  stageBtn.onclick = null;

  if (v.kind === "group_stage" && s.can_advance_playoffs) {
    stageBtn.textContent = t("advancePlayoffs");
    stageBtn.classList.remove("hidden");
    stageBtn.onclick = () => runAdvance("advance_playoffs");
  } else if (v.kind === "swiss" && s.can_pair_next) {
    stageBtn.textContent = t("pairNextSwiss");
    stageBtn.classList.remove("hidden");
    stageBtn.onclick = () => runAdvance("pair_next_round");
  } else if (v.kind === "swiss" && s.can_seed_playoffs) {
    stageBtn.textContent = t("swissToPlayoffs");
    stageBtn.classList.remove("hidden");
    stageBtn.onclick = () => runAdvance("swiss_to_playoffs");
  }
}

function renderSvg() {
  const section = $("svg-section");
  const stage = $("svg-stage");
  const v = state.view;
  if (!v || !v.svg) {
    section.classList.add("hidden");
    stage.textContent = "";
    return;
  }

  section.classList.remove("hidden");
  const parser = new DOMParser();
  const doc = parser.parseFromString(v.svg, "image/svg+xml");
  const svgEl = doc.documentElement;
  if (!svgEl || svgEl.tagName.toLowerCase() !== "svg") {
    section.classList.add("hidden");
    return;
  }

  const attrW = Number(svgEl.getAttribute("width")) || 960;
  state.svgNaturalWidth = attrW;
  stage.textContent = "";
  const imported = document.importNode(svgEl, true);
  stage.appendChild(imported);
  applySvgZoom();
}

function applySvgZoom() {
  const svgEl = $("svg-stage").querySelector("svg");
  if (!svgEl) return;
  const viewportWidth = Math.max(280, $("svg-viewport").clientWidth - 20);
  let targetW;
  if (state.zoomMode === "fit") {
    // Keep a legible scale floor so wide Double-Elim trees remain sharp and swipeable on phones
    const floorRatio = viewportWidth < 520 ? 0.78 : 0.72;
    const minLegible = Math.round(state.svgNaturalWidth * floorRatio);
    targetW =
      viewportWidth < 520
        ? Math.max(viewportWidth, Math.min(state.svgNaturalWidth, minLegible))
        : Math.min(state.svgNaturalWidth, Math.max(viewportWidth, minLegible));
  } else {
    targetW = Math.round(state.svgNaturalWidth * state.zoomScale);
  }
  targetW = Math.max(240, Math.round(targetW));
  svgEl.style.width = `${targetW}px`;

  const pct = Math.max(1, Math.round((targetW / state.svgNaturalWidth) * 100));
  const readout = $("zoom-readout");
  if (readout) readout.textContent = `${pct}%`;

  const panHint = $("svg-pan-hint");
  if (panHint) {
    panHint.classList.toggle("hidden", targetW <= viewportWidth + 6);
  }
}

function buildStandingsTable(rows, mode, advanceCutoff = 0) {
  const wrap = document.createElement("div");
  wrap.className = "table-scroll";
  const table = document.createElement("table");
  table.className = "data-table";

  const headers =
    mode === "swiss"
      ? ["#", "Team", "P", "W-L", "Pts", "Buch", "MBuch", "GD"]
      : ["#", "Team", "P", "W-L", "Pts", "G", "GD"];

  const thead = document.createElement("thead");
  const htr = document.createElement("tr");
  headers.forEach((h, idx) => {
    const th = document.createElement("th");
    th.textContent = h;
    if (idx >= 2) th.className = "num";
    htr.appendChild(th);
  });
  thead.appendChild(htr);

  const tbody = document.createElement("tbody");
  for (const r of rows) {
    const tr = document.createElement("tr");
    if (advanceCutoff > 0 && r.rank <= advanceCutoff) {
      tr.className = "qualifies";
    }
    const cells =
      mode === "swiss"
        ? [
            String(r.rank),
            r.team,
            String(r.played),
            `${r.wins}-${r.losses}`,
            String(r.points),
            String(r.buchholz),
            String(r.median_buchholz),
            r.game_diff >= 0 ? `+${r.game_diff}` : String(r.game_diff),
          ]
        : [
            String(r.rank),
            r.team,
            String(r.played),
            `${r.wins}-${r.losses}`,
            String(r.points),
            `${r.games_won}-${r.games_lost}`,
            r.game_diff >= 0 ? `+${r.game_diff}` : String(r.game_diff),
          ];

    cells.forEach((val, idx) => {
      const td = document.createElement("td");
      td.textContent = val;
      if (idx >= 2) td.className = "num";
      tr.appendChild(td);
    });
    tbody.appendChild(tr);
  }

  table.append(thead, tbody);
  wrap.appendChild(table);
  return wrap;
}

function renderStandings() {
  const section = $("standings-section");
  const body = $("standings-body");
  const sub = $("standings-sub");
  const v = state.view;
  body.textContent = "";
  sub.textContent = "";

  if (!v) {
    section.classList.add("hidden");
    return;
  }

  const s = v.summary;
  if (v.kind === "group_stage") {
    section.classList.remove("hidden");
    $("standings-title").textContent = t("groupStandingsTitle");
    if (s.playoff_seeds && s.playoff_seeds.length > 0) {
      sub.textContent = `Seeds: ${s.playoff_seeds.join(" · ")}`;
    }
    const grid = document.createElement("div");
    grid.className = "groups-grid";
    for (const g of s.groups) {
      const card = document.createElement("div");
      card.className = "group-card";
      const head = document.createElement("div");
      head.className = "group-card-head";
      const h4 = document.createElement("h4");
      h4.textContent = g.name;
      const pill = document.createElement("span");
      pill.className = g.is_complete ? "pill pill-success" : "pill pill-subtle";
      pill.textContent = g.is_complete ? t("statusComplete") : `${g.teams.length} teams`;
      head.append(h4, pill);
      card.append(head, buildStandingsTable(g.standings, "league", s.advance_per_group));
      grid.appendChild(card);
    }
    body.appendChild(grid);
  } else if (v.kind === "swiss") {
    section.classList.remove("hidden");
    $("standings-title").textContent = t("standingsTitle");
    const cutoff = s.standings.length >= 4 ? 4 : 0;
    body.appendChild(buildStandingsTable(s.standings, "swiss", cutoff));
  } else if (v.kind === "round_robin") {
    section.classList.remove("hidden");
    $("standings-title").textContent = t("standingsTitle");
    body.appendChild(buildStandingsTable(s.standings, "league", 0));
  } else {
    section.classList.add("hidden");
  }
}

function collectMatches() {
  const v = state.view;
  if (!v) return [];
  const s = v.summary;
  if (v.kind === "group_stage") {
    const playoffMatches = s.matches || [];
    const groupMatches = (s.groups || []).flatMap((g) => g.matches || []);
    return [...playoffMatches, ...groupMatches];
  }
  return s.matches || [];
}

function quickScorePairs(bestOf) {
  const w = Math.floor(bestOf / 2) + 1;
  const pairs = [];
  for (let l = 0; l < w; l += 1) pairs.push([w, l]);
  for (let l = w - 1; l >= 0; l -= 1) pairs.push([l, w]);
  return pairs;
}

function formatScorePill(m) {
  const st = m.status;
  if (st.kind === "completed") return `${st.home_score} : ${st.away_score}`;
  if (st.kind === "forfeit") return `FF ${st.home_score}:${st.away_score}`;
  if (st.kind === "bye" || st.kind === "double_bye") return t("statusBye");
  if (st.kind === "not_needed") return t("statusNotNeeded");
  return "VS";
}

function renderMatches() {
  const list = $("match-list");
  list.textContent = "";
  const all = collectMatches();
  const filtered = all.filter((m) => {
    if (state.matchFilter === "playable") return m.is_playable;
    if (state.matchFilter === "decided") return m.is_decided && !m.is_bye;
    return true;
  });

  if (filtered.length === 0) {
    const empty = document.createElement("div");
    empty.className = "empty-state";
    const s = state.view && state.view.summary;
    if (state.matchFilter === "playable" && s) {
      if (s.can_advance_playoffs) {
        empty.textContent = t("hintAdvancePlayoffs");
      } else if (s.can_pair_next) {
        empty.textContent = t("hintPairNextSwiss");
      } else if (s.can_seed_playoffs) {
        empty.textContent = t("hintSwissToPlayoffs");
      } else {
        empty.textContent = t("noMatchesFilter");
      }
    } else {
      empty.textContent = t("noMatchesFilter");
    }
    list.appendChild(empty);
    return;
  }

  for (const m of filtered) {
    const card = document.createElement("article");
    card.className = `match-card${m.is_playable ? " playable" : ""}`;

    const top = document.createElement("div");
    top.className = "match-card-top";
    const meta = document.createElement("span");
    meta.textContent = `${m.round_name} · #${m.id}`;
    const bo = document.createElement("span");
    bo.className = "pill pill-subtle";
    bo.textContent = `BO${m.best_of}`;
    top.append(meta, bo);

    const teamsRow = document.createElement("div");
    teamsRow.className = "match-teams";

    const homeEl = document.createElement("span");
    homeEl.className = `team-side home${m.winner && m.winner === m.home ? " winner" : ""}${!m.home ? " muted" : ""}`;
    homeEl.textContent = m.home || t("statusWaiting");
    homeEl.title = m.home || "";

    const vsEl = document.createElement("span");
    vsEl.className = "match-vs";
    vsEl.textContent = formatScorePill(m);

    const awayEl = document.createElement("span");
    awayEl.className = `team-side away${m.winner && m.winner === m.away ? " winner" : ""}${!m.away ? " muted" : ""}`;
    awayEl.textContent = m.away || t("statusWaiting");
    awayEl.title = m.away || "";

    teamsRow.append(homeEl, vsEl, awayEl);
    card.append(top, teamsRow);

    if (m.is_playable && m.home && m.away) {
      const quickRow = document.createElement("div");
      quickRow.className = "quick-scores";
      for (const [hs, as_] of quickScorePairs(m.best_of)) {
        const qbtn = document.createElement("button");
        qbtn.type = "button";
        qbtn.className = "btn btn-secondary quick-score-btn";
        qbtn.textContent = `${hs}-${as_}`;
        qbtn.addEventListener("click", () => submitMatchScore(m, hs, as_));
        quickRow.appendChild(qbtn);
      }
      card.appendChild(quickRow);

      const customRow = document.createElement("div");
      customRow.className = "custom-score-row";
      const inH = document.createElement("input");
      inH.type = "number";
      inH.inputMode = "numeric";
      inH.className = "score-input";
      inH.value = String(m.wins_needed);
      inH.setAttribute("aria-label", `${m.home} score`);

      const sep = document.createElement("span");
      sep.textContent = ":";

      const inA = document.createElement("input");
      inA.type = "number";
      inA.inputMode = "numeric";
      inA.className = "score-input";
      inA.value = "0";
      inA.setAttribute("aria-label", `${m.away} score`);

      const submitBtn = document.createElement("button");
      submitBtn.type = "button";
      submitBtn.className = "btn btn-primary btn-xs";
      submitBtn.textContent = t("submitScore");
      submitBtn.addEventListener("click", () => {
        const rawH = inH.value.trim();
        const rawA = inA.value.trim();
        const numH = Number(rawH);
        const numA = Number(rawA);
        if (rawH === "" || rawA === "" || !Number.isInteger(numH) || !Number.isInteger(numA)) {
          showToast("error", t("invalidIntegerScore"));
          return;
        }
        submitMatchScore(m, numH, numA);
      });

      customRow.append(inH, sep, inA, submitBtn);
      card.appendChild(customRow);

      const ffRow = document.createElement("div");
      ffRow.className = "forfeit-row";
      const ffHome = document.createElement("button");
      ffHome.type = "button";
      ffHome.className = "btn btn-danger-ghost btn-xs";
      ffHome.textContent = `${t("forfeitHome")} (${m.home})`;
      ffHome.addEventListener("click", () => submitForfeit(m, m.home));

      const ffAway = document.createElement("button");
      ffAway.type = "button";
      ffAway.className = "btn btn-danger-ghost btn-xs";
      ffAway.textContent = `${t("forfeitAway")} (${m.away})`;
      ffAway.addEventListener("click", () => submitForfeit(m, m.away));

      ffRow.append(ffHome, ffAway);
      card.appendChild(ffRow);
    }

    list.appendChild(card);
  }
}

function renderExportBox() {
  const v = state.view;
  const box = $("export-box");
  const importBtn = $("btn-import-json");
  if (!v) return;

  if (state.exportTab === "json") {
    box.readOnly = false;
    box.value = v.state_json;
    importBtn.classList.remove("hidden");
  } else if (state.exportTab === "svg") {
    box.readOnly = true;
    box.value = v.svg || t("svgUnavailable");
    importBtn.classList.add("hidden");
  } else if (state.exportTab === "csv") {
    box.readOnly = true;
    box.value = v.csv || "";
    importBtn.classList.add("hidden");
  } else if (state.exportTab === "ical") {
    box.readOnly = true;
    box.value = v.ical || "";
    importBtn.classList.add("hidden");
  } else {
    box.readOnly = true;
    box.value = v.markdown;
    importBtn.classList.add("hidden");
  }
}

function renderAll() {
  applyI18n();
  renderPresets();
  renderHero();
  renderSvg();
  renderStandings();
  renderMatches();
  renderExportBox();
}

function submitMatchScore(m, homeScore, awayScore) {
  hideToast();
  const v = state.view;
  if (!v) return;
  const next = callBridge(
    "record_result_json",
    v.kind,
    v.state_json,
    m.id,
    homeScore,
    awayScore,
    m.group_index || 0,
    m.stage || "playoff",
    state.theme,
    v.title
  );
  if (next) {
    state.view = next;
    if (next.summary && next.summary.is_complete && next.summary.playable_count === 0 && state.matchFilter === "playable") {
      setMatchFilter("decided");
    }
    renderAll();
  }
}

function submitForfeit(m, forfeitingTeam) {
  hideToast();
  const v = state.view;
  if (!v) return;
  const next = callBridge(
    "record_forfeit_json",
    v.kind,
    v.state_json,
    m.id,
    forfeitingTeam,
    m.group_index || 0,
    m.stage || "playoff",
    state.theme,
    v.title
  );
  if (next) {
    state.view = next;
    if (next.summary && next.summary.is_complete && next.summary.playable_count === 0 && state.matchFilter === "playable") {
      setMatchFilter("decided");
    }
    renderAll();
  }
}

function runAdvance(action) {
  hideToast();
  const v = state.view;
  if (!v) return;
  const next = callBridge("advance_stage_json", v.kind, v.state_json, action, state.theme, v.title);
  if (next) {
    state.view = next;
    if (
      (action === "simulate_all" || (next.summary && next.summary.is_complete)) &&
      next.summary &&
      next.summary.playable_count === 0 &&
      state.matchFilter === "playable"
    ) {
      setMatchFilter("decided");
    } else if (
      (action === "advance_playoffs" || action === "pair_next_round" || action === "swiss_to_playoffs") &&
      next.summary &&
      next.summary.playable_count > 0
    ) {
      setMatchFilter("playable");
    }
    renderAll();
  }
}

function updateBuilderVisibility() {
  const kind = $("b-kind").value;
  const isGroup = kind === "group_stage";
  const isElim = kind === "single_elim" || kind === "double_elim";
  const isSwiss = kind === "swiss";
  const isRR = kind === "round_robin";

  $("wrap-finals-bo").classList.toggle("hidden", !(isGroup || isElim));
  $("wrap-group-count").classList.toggle("hidden", !isGroup);
  $("wrap-advance").classList.toggle("hidden", !isGroup);
  $("wrap-playoff-format").classList.toggle("hidden", !isGroup);
  $("wrap-swiss-rounds").classList.toggle("hidden", !isSwiss);
  $("wrap-allow-reset").classList.toggle(
    "hidden",
    !(kind === "double_elim" || (isGroup && $("b-playoff-format").value === "double_elim"))
  );
  $("wrap-double-leg").classList.toggle("hidden", !(isGroup || isRR));
}

function downloadText(filename, content, mime) {
  const blob = new Blob([content], { type: mime });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

function initEvents() {
  $("btn-lang").addEventListener("click", () => {
    state.lang = state.lang === "zh" ? "en" : "zh";
    renderAll();
  });

  $("btn-theme").addEventListener("click", () => {
    setTheme(state.theme === "light" ? "dark" : "light");
  });

  $("toast-close").addEventListener("click", hideToast);
  $("btn-sim-next").addEventListener("click", () => runAdvance("simulate_next"));
  $("btn-sim-all").addEventListener("click", () => runAdvance("simulate_all"));
  $("btn-reset-preset").addEventListener("click", () => loadPreset(state.activePresetId || "group_playoffs_8"));

  $("btn-zoom-fit").addEventListener("click", () => {
    state.zoomMode = "fit";
    applySvgZoom();
  });
  $("btn-zoom-100").addEventListener("click", () => {
    state.zoomMode = "scale";
    state.zoomScale = 1;
    applySvgZoom();
  });
  $("btn-zoom-in").addEventListener("click", () => {
    const svgEl = $("svg-stage").querySelector("svg");
    if (state.zoomMode === "fit" && svgEl) {
      const currentW = svgEl.getBoundingClientRect().width || state.svgNaturalWidth;
      state.zoomScale = Number((currentW / state.svgNaturalWidth).toFixed(2));
    }
    state.zoomMode = "scale";
    state.zoomScale = Math.min(2.2, Number((state.zoomScale + 0.2).toFixed(2)));
    applySvgZoom();
  });
  $("btn-zoom-out").addEventListener("click", () => {
    const svgEl = $("svg-stage").querySelector("svg");
    if (state.zoomMode === "fit" && svgEl) {
      const currentW = svgEl.getBoundingClientRect().width || state.svgNaturalWidth;
      state.zoomScale = Number((currentW / state.svgNaturalWidth).toFixed(2));
    }
    state.zoomMode = "scale";
    state.zoomScale = Math.max(0.35, Number((state.zoomScale - 0.2).toFixed(2)));
    applySvgZoom();
  });

  $("btn-download-svg").addEventListener("click", () => {
    if (state.view && state.view.svg) {
      downloadText(`moonleague-${state.view.kind}.svg`, state.view.svg, "image/svg+xml;charset=utf-8");
    }
  });

  window.addEventListener("resize", () => {
    if (state.zoomMode === "fit") applySvgZoom();
  });

  document.querySelectorAll("[data-filter]").forEach((btn) => {
    btn.addEventListener("click", () => {
      setMatchFilter(btn.getAttribute("data-filter"));
      renderMatches();
    });
  });

  document.querySelectorAll("[data-export-tab]").forEach((btn) => {
    btn.addEventListener("click", () => {
      document.querySelectorAll("[data-export-tab]").forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      state.exportTab = btn.getAttribute("data-export-tab");
      renderExportBox();
    });
  });

  $("btn-copy-export").addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText($("export-box").value);
      showToast("success", t("copied"));
    } catch {
      $("export-box").select();
      document.execCommand("copy");
      showToast("success", t("copied"));
    }
  });

  $("btn-download-export").addEventListener("click", () => {
    if (!state.view) return;
    const ext =
      state.exportTab === "json"
        ? "json"
        : state.exportTab === "svg"
          ? "svg"
          : state.exportTab === "csv"
            ? "csv"
            : state.exportTab === "ical"
              ? "ics"
              : "md";
    const mime =
      ext === "json"
        ? "application/json;charset=utf-8"
        : ext === "svg"
          ? "image/svg+xml;charset=utf-8"
          : ext === "csv"
            ? "text/csv;charset=utf-8"
            : ext === "ics"
              ? "text/calendar;charset=utf-8"
              : "text/markdown;charset=utf-8";
    downloadText(`moonleague-${state.view.kind}.${ext}`, $("export-box").value, mime);
  });

  $("btn-import-json").addEventListener("click", () => {
    hideToast();
    if (!state.view) return;
    const raw = $("export-box").value;
    const next = callBridge("inspect_tournament_json", state.view.kind, raw, state.theme, state.view.title);
    if (next) {
      state.view = next;
      renderAll();
      showToast("success", t("imported"));
    }
  });

  $("b-kind").addEventListener("change", updateBuilderVisibility);
  $("b-playoff-format").addEventListener("change", updateBuilderVisibility);

  $("btn-fill-xss").addEventListener("click", () => {
    $("b-kind").value = "single_elim";
    updateBuilderVisibility();
    $("b-title").value = "XSS Escape Guard Test";
    $("b-teams").value = '<script>alert("XSS")</script>\nT1 & GenG\nBLG <Pro>\n"G2" Esports';
  });

  $("builder-form").addEventListener("submit", (e) => {
    e.preventDefault();
    hideToast();
    const teams = $("b-teams")
      .value.split(/\r?\n/)
      .map((s) => s.trim())
      .filter(Boolean);
    const req = {
      kind: $("b-kind").value,
      title: $("b-title").value.trim(),
      teams,
      format_bo: Number($("b-format-bo").value),
      finals_bo: Number($("b-finals-bo").value),
      group_count: Number($("b-group-count").value),
      advance_per_group: Number($("b-advance").value),
      playoff_format: $("b-playoff-format").value,
      swiss_rounds: Number($("b-swiss-rounds").value),
      allow_reset: $("b-allow-reset").checked,
      double_leg: $("b-double-leg").checked,
      theme: state.theme,
    };
    const next = callBridge("create_tournament_json", JSON.stringify(req));
    if (next) {
      state.activePresetId = "";
      state.view = next;
      state.zoomMode = "fit";
      if (next.summary && next.summary.playable_count > 0) {
        setMatchFilter("playable");
      }
      $("builder-panel").open = false;
      renderAll();
      showToast("success", t("createdOk"));
    }
  });
}

function bootstrap() {
  $("engine-version").textContent = `v${engine.engine_version()}`;
  $("schema-badge").textContent = `Schema v${engine.schema_version()}`;
  const presets = callBridge("list_presets_json");
  if (presets) {
    state.presets = presets;
  }
  updateBuilderVisibility();
  initEvents();
  loadPreset("group_playoffs_8");
}

bootstrap();
