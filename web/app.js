(() => {
  const studio = window.DrherWireStudio;
  const st = () => studio.getState();

  function logWire(dir, op, bytes, note) {
    const s = st();
    const req = dir === "C→H" && op >= 10 && op <= 29 ? ++s.reqSeq : 0;
    s.wireEvents.unshift({ dir, op, req, bytes, note });
    if (s.wireEvents.length > 24) s.wireEvents.pop();
  }

  function currentProject() {
    const s = st();
    return s.projects.find((p) => p.id === s.activeProject) || s.projects[0];
  }

  function panesInActiveView(proj) {
    if (!proj) return [];
    const fallbackView = proj.views[0] || "main";
    const activeView = st().activeView;
    return proj.panes.filter((p) => (p.view || fallbackView) === activeView);
  }

  function ensureFocusInActiveView(proj) {
    const visible = panesInActiveView(proj);
    const s = st();
    if (visible.length > 0 && !visible.some((p) => p.id === s.focusedPane)) {
      s.focusedPane = visible[0].id;
    }
  }

  function setLayout(mode) {
    st().layout = mode;
    document.getElementById("workspaceRoot").className = "workspace layout-" + mode;
    document.querySelectorAll("#layoutSwitcher button").forEach((b) => {
      b.classList.toggle("active", b.dataset.layout === mode);
    });
    render();
  }

  function setTheme(theme) {
    st().theme = theme;
    document.documentElement.setAttribute("data-theme", theme);
    document.getElementById("themeSelect").value = theme;
    studio.renderThemeExport(theme);
  }

  function splitPane(axisLabel) {
    const proj = currentProject();
    if (!proj) return;
    const s = st();
    const id = s.nextID++;
    proj.panes.push({
      id,
      view: s.activeView,
      agentName: "shell",
      authenticated: false,
      agentLabel: "quiet",
      prompt: "",
      lines: [
        `$ # new ${axisLabel} split pane-${id} in ${proj.name} (${s.activeView})`,
        "$ drher list",
      ],
    });
    s.focusedPane = id;
    logWire("C→H", 12, 52, `Divide(${axisLabel}) -> pane-${id}`);
    logWire("H→C", 4, 32, `OK id=${id}`);
    render();
  }

  function parkPane(paneID) {
    const proj = currentProject();
    if (!proj || proj.panes.length <= 1) return;
    const idx = proj.panes.findIndex((p) => p.id === paneID);
    if (idx < 0) return;
    const [removed] = proj.panes.splice(idx, 1);
    const s = st();
    const parkID = s.nextID++;
    s.parks.push({
      parkID,
      projectID: proj.id,
      pane: removed,
      expiresAt: Date.now() + 8000,
    });
    ensureFocusInActiveView(proj);
    logWire("C→H", 17, 41, `Close pane-${paneID} -> park-${parkID} (8s)`);
    render();
  }

  function restorePark(parkID) {
    const s = st();
    const idx = s.parks.findIndex((pk) => pk.parkID === parkID);
    if (idx < 0) return;
    const [pk] = s.parks.splice(idx, 1);
    const proj = s.projects.find((p) => p.id === pk.projectID);
    if (proj) {
      proj.panes.push(pk.pane);
      s.activeProject = proj.id;
      s.activeView = pk.pane.view || proj.views[0] || "main";
      s.focusedPane = pk.pane.id;
    }
    logWire("C→H", 18, 40, `Restore park-${parkID} -> pane-${pk.pane.id}`);
    render();
  }

  function resolvePrompt(paneID, approved) {
    for (const proj of st().projects) {
      const pn = proj.panes.find((p) => p.id === paneID);
      if (pn && pn.agentLabel === "needs_you") {
        applyPromptResolution(pn, paneID, approved);
        return;
      }
    }
  }

  function applyPromptResolution(pn, paneID, approved) {
    pn.agentLabel = approved ? "working" : "quiet";
    pn.lines.push(
      approved
        ? "[Reply Action=1] Approved — continuing agent run..."
        : "[Reply Action=2] Rejected by operator."
    );
    pn.prompt = "";
    logWire("C→H", 28, 62, `Reply pane-${paneID} action=${approved ? 1 : 2}`);
    render();
  }

  function simulatePrompt() {
    const proj = currentProject();
    if (!proj) return;
    const visible = panesInActiveView(proj);
    const focused = st().focusedPane;
    const pn = visible.find((p) => p.id === focused) || visible[0] || proj.panes[0];
    if (!pn) return;
    pn.authenticated = true;
    pn.agentName = pn.agentName === "shell" ? "traycer-agent" : pn.agentName;
    pn.agentLabel = "needs_you";
    pn.prompt = "Run `just check` across linux/{amd64,arm64} matrix?";
    pn.lines.push("[OSC 7501] Prompt serial=9 awaiting authenticated Reply");
    logWire("H→C", 5, 328, `Tree pane-${pn.id} label=NeedsYou`);
    render();
  }

  function renderParkList() {
    const pl = document.getElementById("parkList");
    const parks = st().parks;
    if (parks.length === 0) {
      pl.innerHTML =
        '<div style="font-size:12px;color:var(--muted)">No active close reservations.</div>';
      return;
    }
    pl.innerHTML = "";
    const now = Date.now();
    for (const pk of parks) {
      pl.appendChild(buildParkToast(pk, now));
    }
  }

  function buildParkToast(pk, now) {
    const rem = Math.max(0, (pk.expiresAt - now) / 1000).toFixed(1);
    const div = document.createElement("div");
    div.className = "park-toast";
    div.dataset.parkId = String(pk.parkID);
    const span = document.createElement("span");
    span.innerHTML = `⟲ park-${pk.parkID} (pane-${pk.pane.id}) · <strong class="park-countdown">${rem}s</strong>`;
    const btn = document.createElement("button");
    btn.textContent = "Restore";
    btn.onclick = () => restorePark(pk.parkID);
    div.append(span, btn);
    return div;
  }

  function updateParkCountdownsInPlace() {
    const s = st();
    if (s.parks.length === 0) return;
    const now = Date.now();
    const prevLen = s.parks.length;
    s.parks = s.parks.filter((pk) => pk.expiresAt > now);
    if (s.parks.length !== prevLen) {
      renderParkList();
      return;
    }
    for (const pk of s.parks) {
      const rem = Math.max(0, (pk.expiresAt - now) / 1000).toFixed(1);
      const el = document.querySelector(
        `#parkList .park-toast[data-park-id="${pk.parkID}"] .park-countdown`
      );
      if (el) el.textContent = `${rem}s`;
    }
  }

  function renderMachinePills() {
    const s = st();
    const mp = document.getElementById("machinePills");
    mp.innerHTML = "";
    for (const m of s.machines) {
      const b = document.createElement("button");
      b.className = "pill-btn" + (m.id === s.activeMachine ? " active" : "");
      b.textContent = m.label;
      b.onclick = () => selectMachine(m.id);
      mp.appendChild(b);
    }
  }

  function selectMachine(machineID) {
    const s = st();
    s.activeMachine = machineID;
    const first = s.projects.find((p) => p.machine === machineID);
    if (first) {
      s.activeProject = first.id;
      s.activeView = first.views[0];
      ensureFocusInActiveView(first);
    }
    render();
  }

  function renderViewTabs(proj) {
    const vt = document.getElementById("viewTabs");
    vt.innerHTML = "";
    if (!proj) return;
    const s = st();
    for (const v of proj.views) {
      const b = document.createElement("button");
      b.className = "pill-btn" + (v === s.activeView ? " active" : "");
      b.textContent = v;
      b.onclick = () => {
        st().activeView = v;
        ensureFocusInActiveView(proj);
        render();
      };
      vt.appendChild(b);
    }
  }

  function countNeedsYou() {
    let total = 0;
    for (const p of st().projects) {
      total += p.panes.filter((pn) => pn.agentLabel === "needs_you").length;
    }
    return total;
  }

  function renderNeedsYouBadge() {
    const needsCount = countNeedsYou();
    const badge = document.getElementById("needsYouBadge");
    badge.className = needsCount > 0 ? "attention-pill" : "attention-pill clear";
    badge.textContent =
      needsCount > 0 ? `▲ ${needsCount} NeedsYou` : "✓ All Agents Nominal";
  }

  function renderProjectTree() {
    const s = st();
    const pt = document.getElementById("projectTree");
    pt.innerHTML = "";
    for (const p of s.projects) {
      pt.appendChild(buildProjectCard(p, s));
    }
  }

  function buildProjectCard(p, s) {
    const card = document.createElement("div");
    card.className = "project-card" + (p.id === s.activeProject ? " active" : "");
    const title = document.createElement("div");
    title.className = "project-title";
    title.innerHTML = `<span>${p.name}</span><span style="color:var(--muted);font-size:11px">@${p.machine}</span>`;
    card.onclick = () => {
      const cur = st();
      cur.activeProject = p.id;
      cur.activeMachine = p.machine;
      cur.activeView = p.views[0];
      ensureFocusInActiveView(p);
      render();
    };
    card.appendChild(title);
    for (const pn of p.panes) {
      card.appendChild(buildProjectPaneRow(p, pn, s.focusedPane));
    }
    return card;
  }

  function buildProjectPaneRow(p, pn, focusedPane) {
    const row = document.createElement("div");
    row.className = "pane-row" + (pn.id === focusedPane ? " focused" : "");
    row.innerHTML = `<span>● pane-${pn.id} · ${pn.agentName} <small style="color:var(--muted)">[${pn.view || "main"}]</small></span><span>${pn.agentLabel}</span>`;
    row.onclick = (e) => {
      e.stopPropagation();
      const cur = st();
      cur.activeProject = p.id;
      cur.activeMachine = p.machine;
      cur.activeView = pn.view || p.views[0] || "main";
      cur.focusedPane = pn.id;
      render();
    };
    return row;
  }

  function visibleGridPanes(proj) {
    if (!proj) return [];
    const s = st();
    const panes = panesInActiveView(proj);
    if (s.layout !== "focus") return panes;
    const focused = panes.filter((p) => p.id === s.focusedPane);
    return focused.length > 0 ? focused : panes.slice(0, 1);
  }

  function buildPaneHeader(pn) {
    const head = document.createElement("div");
    head.className = "pane-head";
    const authTag = pn.authenticated ? "✓ AUTH · " : "";
    head.innerHTML = `<span><strong>pane-${pn.id}</strong> · ${pn.agentName}</span>`;
    const rightHead = document.createElement("div");
    rightHead.style.display = "flex";
    rightHead.style.gap = "6px";
    rightHead.style.alignItems = "center";
    rightHead.innerHTML = `<span class="agent-badge ${pn.agentLabel}">${authTag}${pn.agentLabel.toUpperCase()}</span>`;
    const closeBtn = document.createElement("button");
    closeBtn.className = "icon-btn";
    closeBtn.textContent = "×";
    closeBtn.title = "Park pane for 8s";
    closeBtn.onclick = (e) => {
      e.stopPropagation();
      parkPane(pn.id);
    };
    rightHead.appendChild(closeBtn);
    head.appendChild(rightHead);
    return head;
  }

  function buildPromptBanner(pn) {
    const banner = document.createElement("div");
    banner.className = "prompt-banner";
    banner.innerHTML = `<span>▲ <strong>[AUTH]</strong> ${pn.prompt}</span>`;
    const acts = document.createElement("div");
    acts.className = "prompt-actions";
    const yes = document.createElement("button");
    yes.className = "btn-approve";
    yes.textContent = "Approve";
    yes.onclick = (e) => {
      e.stopPropagation();
      resolvePrompt(pn.id, true);
    };
    const no = document.createElement("button");
    no.className = "btn-reject";
    no.textContent = "Reject";
    no.onclick = (e) => {
      e.stopPropagation();
      resolvePrompt(pn.id, false);
    };
    acts.append(yes, no);
    banner.appendChild(acts);
    return banner;
  }

  function buildPaneInputRow(pn) {
    const inputRow = document.createElement("div");
    inputRow.className = "term-input-row";
    const inp = document.createElement("input");
    inp.placeholder = `Send input to pane-${pn.id} (Enter)...`;
    inp.onclick = (e) => e.stopPropagation();
    inp.onkeydown = (e) => {
      if (e.key === "Enter" && inp.value.trim() !== "") {
        pn.lines.push("$ " + inp.value);
        logWire("C→H", 22, 41 + inp.value.length, `Input Commit pane-${pn.id}`);
        inp.value = "";
        render();
      }
    };
    inputRow.appendChild(inp);
    return inputRow;
  }

  function buildPaneCard(pn, focusedPane) {
    const card = document.createElement("div");
    card.className =
      "pane-card" +
      (pn.id === focusedPane ? " focused" : "") +
      (pn.agentLabel === "needs_you" ? " needs-you" : "");
    card.onclick = (e) => {
      if (e.target && e.target.tagName === "INPUT") return;
      if (st().focusedPane !== pn.id) {
        st().focusedPane = pn.id;
        render();
      }
    };
    card.appendChild(buildPaneHeader(pn));
    const body = document.createElement("div");
    body.className = "term-body";
    body.textContent = pn.lines.join("\n");
    card.appendChild(body);
    if (pn.agentLabel === "needs_you" && pn.prompt) {
      card.appendChild(buildPromptBanner(pn));
    }
    card.appendChild(buildPaneInputRow(pn));
    return card;
  }

  function renderPaneGrid(proj) {
    const grid = document.getElementById("paneGrid");
    grid.innerHTML = "";
    const focused = st().focusedPane;
    for (const pn of visibleGridPanes(proj)) {
      grid.appendChild(buildPaneCard(pn, focused));
    }
  }

  function renderWireLog() {
    const ops = studio.OP_NAMES;
    document.getElementById("wireLog").innerHTML = st()
      .wireEvents.map(
        (e) =>
          `<div class="wire-entry"><span><strong>${e.dir}</strong> Op ${e.op} (${ops[e.op] || e.op})</span><span>${e.note} · ${e.bytes}B</span></div>`
      )
      .join("");
  }

  function render() {
    renderMachinePills();
    const proj = currentProject();
    ensureFocusInActiveView(proj);
    renderViewTabs(proj);
    renderNeedsYouBadge();
    renderProjectTree();
    renderParkList();
    const s = st();
    document.getElementById("activeCrumb").textContent = proj
      ? `${proj.name} · view:${s.activeView} · layout:${s.layout}`
      : "";
    renderPaneGrid(proj);
    renderWireLog();
  }

  const PALETTE_ACTIONS = [
    { label: "Split Active Pane Right (%)", run: () => splitPane("LeftRight") },
    { label: "Split Active Pane Down (\")", run: () => splitPane("TopBottom") },
    { label: "Park Active Pane (8s Undo)", run: () => parkPane(st().focusedPane) },
    {
      label: "Restore Latest Parked Subtree",
      run: () => {
        const parks = st().parks;
        if (parks.length > 0) restorePark(parks[parks.length - 1].parkID);
      },
    },
    { label: "Simulate Authenticated OSC 7501 Agent Prompt", run: simulatePrompt },
    { label: "Switch Layout: Studio (Rail + Grid + Wire Inspector)", run: () => setLayout("studio") },
    { label: "Switch Layout: Rail", run: () => setLayout("rail") },
    { label: "Switch Layout: Focus", run: () => setLayout("focus") },
    { label: "Theme: Obsidian Geist", run: () => setTheme("obsidian") },
    { label: "Theme: Tokyo Night", run: () => setTheme("tokyo") },
    { label: "Theme: Catppuccin Mocha", run: () => setTheme("mocha") },
    { label: "Theme: Solar Daylight", run: () => setTheme("daylight") },
  ];

  function openPalette() {
    document.getElementById("paletteModal").classList.remove("hidden");
    const inp = document.getElementById("paletteInput");
    inp.value = "";
    renderPaletteList("");
    inp.focus();
  }

  function closePalette() {
    document.getElementById("paletteModal").classList.add("hidden");
  }

  function renderPaletteList(q) {
    const box = document.getElementById("paletteResults");
    const needle = q.toLowerCase().trim();
    box.innerHTML = "";
    PALETTE_ACTIONS.filter((a) => !needle || a.label.toLowerCase().includes(needle)).forEach(
      (a) => {
        const row = document.createElement("div");
        row.className = "palette-item";
        row.textContent = a.label;
        row.onclick = () => {
          closePalette();
          a.run();
        };
        box.appendChild(row);
      }
    );
  }

  function makeWorktreeProject(machine, id, paneID) {
    return {
      id,
      machine,
      name: `/workspace/worktree-${id}`,
      views: ["main"],
      panes: [
        {
          id: paneID,
          view: "main",
          agentName: "shell",
          authenticated: false,
          agentLabel: "quiet",
          prompt: "",
          lines: [`$ cd /workspace/worktree-${id}`],
        },
      ],
    };
  }

  function openNewWorktree() {
    const s = st();
    const id = s.nextID++;
    const paneID = s.nextID++;
    s.projects.push(makeWorktreeProject(s.activeMachine, id, paneID));
    s.activeProject = id;
    s.activeView = "main";
    s.focusedPane = paneID;
    logWire("C→H", 10, 58, `Open /workspace/worktree-${id}`);
    render();
  }

  document.querySelectorAll("#layoutSwitcher button").forEach((b) => {
    b.onclick = () => setLayout(b.dataset.layout);
  });
  document.getElementById("themeSelect").onchange = (e) => setTheme(e.target.value);
  document.getElementById("splitRightBtn").onclick = () => splitPane("LeftRight");
  document.getElementById("splitDownBtn").onclick = () => splitPane("TopBottom");
  document.getElementById("simPromptBtn").onclick = simulatePrompt;
  document.getElementById("openPaletteBtn").onclick = openPalette;
  document.getElementById("newProjectBtn").onclick = openNewWorktree;

  document.querySelectorAll(".inspector-tabs button").forEach((btn) => {
    btn.onclick = () => {
      document.querySelectorAll(".inspector-tabs button").forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      document.getElementById("wireTab").classList.toggle("hidden", btn.dataset.tab !== "wire");
      document.getElementById("themeTab").classList.toggle("hidden", btn.dataset.tab !== "theme");
    };
  });

  document.getElementById("loadSampleBtn").onclick = () => {
    const key = document.getElementById("frameSampleSelect").value;
    document.getElementById("hexInput").value = studio.SAMPLE_FRAMES[key];
    studio.decodeHexFrame();
  };
  document.getElementById("hexInput").oninput = studio.decodeHexFrame;

  document.getElementById("paletteModal").onclick = (e) => {
    if (e.target.id === "paletteModal") closePalette();
  };
  document.getElementById("paletteInput").oninput = (e) => renderPaletteList(e.target.value);

  window.addEventListener("keydown", (e) => {
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
      e.preventDefault();
      openPalette();
    } else if (e.key === "Escape") {
      closePalette();
    }
  });

  setInterval(updateParkCountdownsInPlace, 150);

  document.getElementById("hexInput").value = studio.SAMPLE_FRAMES.hello;
  setLayout("studio");
  setTheme("obsidian");
  studio.decodeHexFrame();
})();
