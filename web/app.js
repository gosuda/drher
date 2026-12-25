(() => {
  const OP_NAMES = {
    1: "Hello",
    2: "Welcome",
    3: "Failure",
    4: "OK",
    5: "Tree",
    10: "Open",
    11: "NewView",
    12: "Divide",
    15: "Proportion",
    17: "Close (Park)",
    18: "Restore",
    19: "Detach",
    20: "Watch",
    22: "Input",
    23: "Bounds",
    24: "Range",
    25: "Acquire",
    26: "Resize",
    27: "Release",
    28: "Reply",
    29: "Seen",
    30: "Picture",
    31: "Ack",
    32: "Reject",
    36: "LeaseEnded",
  };

  const SAMPLE_FRAMES = {
    hello:
      "46000000 0000 0100 0000000000000000 0000000000000000 " +
      "a1b2c3d4e5f60718293a4b5c6d7e8f90 0100 0100 0000000000000000 " +
      "00000003 0004 0002 40 0010 00001000 0001 00",
    welcome:
      "54000000 0000 0200 0000000000000000 0000000000000000 " +
      "9f8e7d6c5b4a39281706f5e4d3c2b1a0 0100000000000000 0100000000000000 " +
      "0100 0000000000000000 00000003 0004 0002 40 0010 00001000 0001 00",
    open:
      "37000000 0100 0a00 0100000000000000 0100000000000000 " +
      "0100000000000000 0b000000 2f776f726b2f6472686572 00000000 5000 1800",
    reply:
      "3e000000 0100 1c00 0100000000000000 0700000000000000 " +
      "0300000000000000 0100000000000000 0b00000000000000 0500000000000000 02 01 00000000",
  };

  const state = {
    layout: "studio",
    theme: "obsidian",
    activeMachine: "local",
    activeProject: 1,
    activeView: "main",
    focusedPane: 3,
    nextID: 12,
    reqSeq: 4,
    machines: [
      { id: "local", label: "local (host.sock)", online: true },
      { id: "gpu-box.ts.net", label: "gpu-box.ts.net", online: true },
    ],
    projects: [
      {
        id: 1,
        machine: "local",
        name: "/workspace/drher",
        views: ["main", "bench"],
        panes: [
          {
            id: 3,
            view: "main",
            agentName: "claude-code",
            authenticated: true,
            agentLabel: "needs_you",
            prompt: "Approve Wire v1 whole-tree reservation check on Scope 0?",
            lines: [
              "$ logos test ./wire/... ./session/... ./runtime/...",
              "ok   github.com/gosuda/drher/wire      0.41s",
              "ok   github.com/gosuda/drher/session   0.28s",
              "ok   github.com/gosuda/drher/runtime   0.63s",
              "[OSC 7501] authenticated prompt serial=5 kind=approval",
            ],
          },
          {
            id: 4,
            view: "main",
            agentName: "codex",
            authenticated: true,
            agentLabel: "working",
            prompt: "",
            lines: [
              "$ drher list --json | jq '.projects[0].panes'",
              "watching pane-3 (Picture rev 18 -> 19 diff 42 B, Acked)",
              "size lease held by persistent peer #1 (29.4s remaining)",
            ],
          },
          {
            id: 5,
            view: "bench",
            agentName: "bench-runner",
            authenticated: true,
            agentLabel: "done",
            prompt: "",
            lines: [
              "$ logos test -bench=. ./screen/... ./vt/...",
              "BenchmarkScreenDiff512Rows-8   41200   28410 ns/op   0 allocs/op",
            ],
          },
        ],
      },
      {
        id: 2,
        machine: "gpu-box.ts.net",
        name: "/srv/wayland-bench",
        views: ["main"],
        panes: [
          {
            id: 8,
            view: "main",
            agentName: "shell",
            authenticated: false,
            agentLabel: "done",
            prompt: "",
            lines: [
              "$ drher-gui --check-render --width 1280 --height 800",
              "drher-gui headless frame ok (1280x800)",
            ],
          },
        ],
      },
    ],
    parks: [],
    wireEvents: [
      { dir: "C→H", op: 1, req: 0, bytes: 70, note: "Hello v1..1 Persistent" },
      { dir: "H→C", op: 2, req: 0, bytes: 84, note: "Welcome Peer=1 Epoch=1" },
      { dir: "H→C", op: 5, req: 0, bytes: 312, note: "Tree Scope[0] Layout=4" },
      { dir: "C→H", op: 20, req: 1, bytes: 32, note: "Watch pane-3" },
      { dir: "H→C", op: 30, req: 0, bytes: 640, note: "Picture Base=0→19" },
      { dir: "C→H", op: 31, req: 0, bytes: 56, note: "Ack Base=0→19" },
    ],
  };

  function logWire(dir, op, bytes, note) {
    const req = dir === "C→H" && op >= 10 && op <= 29 ? ++state.reqSeq : 0;
    state.wireEvents.unshift({ dir, op, req, bytes, note });
    if (state.wireEvents.length > 24) state.wireEvents.pop();
  }

  function currentProject() {
    return (
      state.projects.find((p) => p.id === state.activeProject) ||
      state.projects[0]
    );
  }

  function panesInActiveView(proj) {
    if (!proj) return [];
    const fallbackView = proj.views[0] || "main";
    return proj.panes.filter((p) => (p.view || fallbackView) === state.activeView);
  }

  function ensureFocusInActiveView(proj) {
    const visible = panesInActiveView(proj);
    if (visible.length > 0 && !visible.some((p) => p.id === state.focusedPane)) {
      state.focusedPane = visible[0].id;
    }
  }

  function setLayout(mode) {
    state.layout = mode;
    const root = document.getElementById("workspaceRoot");
    root.className = "workspace layout-" + mode;
    document.querySelectorAll("#layoutSwitcher button").forEach((b) => {
      b.classList.toggle("active", b.dataset.layout === mode);
    });
    render();
  }

  function setTheme(theme) {
    state.theme = theme;
    document.documentElement.setAttribute("data-theme", theme);
    document.getElementById("themeSelect").value = theme;
    renderThemeExport();
  }

  function splitPane(axisLabel) {
    const proj = currentProject();
    if (!proj) return;
    const id = state.nextID++;
    proj.panes.push({
      id,
      view: state.activeView,
      agentName: "shell",
      authenticated: false,
      agentLabel: "quiet",
      prompt: "",
      lines: [
        `$ # new ${axisLabel} split pane-${id} in ${proj.name} (${state.activeView})`,
        "$ drher list",
      ],
    });
    state.focusedPane = id;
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
    const parkID = state.nextID++;
    state.parks.push({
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
    const idx = state.parks.findIndex((pk) => pk.parkID === parkID);
    if (idx < 0) return;
    const [pk] = state.parks.splice(idx, 1);
    const proj = state.projects.find((p) => p.id === pk.projectID);
    if (proj) {
      proj.panes.push(pk.pane);
      state.activeProject = proj.id;
      state.activeView = pk.pane.view || proj.views[0] || "main";
      state.focusedPane = pk.pane.id;
    }
    logWire("C→H", 18, 40, `Restore park-${parkID} -> pane-${pk.pane.id}`);
    render();
  }

  function resolvePrompt(paneID, approved) {
    for (const proj of state.projects) {
      const pn = proj.panes.find((p) => p.id === paneID);
      if (pn && pn.agentLabel === "needs_you") {
        pn.agentLabel = approved ? "working" : "quiet";
        pn.lines.push(
          approved
            ? "[Reply Action=1] Approved — continuing agent run..."
            : "[Reply Action=2] Rejected by operator."
        );
        pn.prompt = "";
        logWire("C→H", 28, 62, `Reply pane-${paneID} action=${approved ? 1 : 2}`);
        render();
        return;
      }
    }
  }

  function simulatePrompt() {
    const proj = currentProject();
    const visible = panesInActiveView(proj);
    const pn =
      visible.find((p) => p.id === state.focusedPane) || visible[0] || proj.panes[0];
    if (!pn) return;
    pn.authenticated = true;
    pn.agentName = pn.agentName === "shell" ? "traycer-agent" : pn.agentName;
    pn.agentLabel = "needs_you";
    pn.prompt = "Run `just check` across linux/{amd64,arm64} matrix?";
    pn.lines.push("[OSC 7501] Prompt serial=9 awaiting authenticated Reply");
    logWire("H→C", 5, 328, `Tree pane-${pn.id} label=NeedsYou`);
    render();
  }

  function decodeHexFrame() {
    const rawHex = document
      .getElementById("hexInput")
      .value.replace(/[^0-9a-fA-F]/g, "");
    const out = document.getElementById("decodedFields");
    if (rawHex.length < 48 || rawHex.length % 2 !== 0) {
      out.innerHTML =
        '<div class="field-row"><span>Error</span><span>Need >= 24-byte v1 header (48 hex chars)</span></div>';
      return;
    }
    const bytes = new Uint8Array(
      rawHex.match(/.{1,2}/g).map((b) => parseInt(b, 16))
    );
    const dv = new DataView(bytes.buffer);
    const length = dv.getUint32(0, true);
    const version = dv.getUint16(4, true);
    const op = dv.getUint16(6, true);
    const epoch = dv.getBigUint64(8, true);
    const req = dv.getBigUint64(16, true);
    const opLabel = OP_NAMES[op] || `Unknown(${op})`;
    const matchNote =
      length === bytes.length
        ? `${length} B (exact match)`
        : `${length} B declared (${bytes.length} B provided)`;

    out.innerHTML = [
      ["Header.Length [0..4]", matchNote],
      ["Header.Version [4..6]", version === 0 ? "0 (Negotiation)" : `v${version}`],
      ["Header.Op [6..8]", `${op} (${opLabel})`],
      ["Header.Epoch [8..16]", epoch.toString()],
      ["Header.Request [16..24]", req.toString()],
      ["Payload Bytes", `${Math.max(bytes.length - 24, 0)} B`],
    ]
      .map(
        ([k, v]) =>
          `<div class="field-row"><span style="color:var(--muted)">${k}</span><code>${v}</code></div>`
      )
      .join("");
  }

  function renderThemeExport() {
    const styles = getComputedStyle(document.documentElement);
    const keys = [
      ["ground", "--ground"],
      ["surface", "--surface"],
      ["elevated", "--elevated"],
      ["focus", "--focus"],
      ["ink", "--ink"],
      ["needs_you", "--needs-you"],
      ["done", "--done"],
      ["park", "--park"],
    ];
    const grid = document.getElementById("swatchGrid");
    const lines = [`# drher theme: ${state.theme}`];
    grid.innerHTML = "";
    for (const [name, cssVar] of keys) {
      const val = styles.getPropertyValue(cssVar).trim();
      lines.push(`${name} = "${val}"`);
      const div = document.createElement("div");
      div.className = "swatch";
      div.innerHTML = `<span class="swatch-box" style="background:${val}"></span><span>${name}<br><code>${val}</code></span>`;
      grid.appendChild(div);
    }
    document.getElementById("themeExportCode").textContent = lines.join("\n");
  }

  function renderParkList() {
    const pl = document.getElementById("parkList");
    pl.innerHTML = "";
    if (state.parks.length === 0) {
      pl.innerHTML =
        '<div style="font-size:12px;color:var(--muted)">No active close reservations.</div>';
      return;
    }
    const now = Date.now();
    for (const pk of state.parks) {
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
      pl.appendChild(div);
    }
  }

  function updateParkCountdownsInPlace() {
    if (state.parks.length === 0) return;
    const now = Date.now();
    const prevLen = state.parks.length;
    state.parks = state.parks.filter((pk) => pk.expiresAt > now);
    if (state.parks.length !== prevLen) {
      renderParkList();
      return;
    }
    for (const pk of state.parks) {
      const rem = Math.max(0, (pk.expiresAt - now) / 1000).toFixed(1);
      const el = document.querySelector(
        `#parkList .park-toast[data-park-id="${pk.parkID}"] .park-countdown`
      );
      if (el) {
        el.textContent = `${rem}s`;
      }
    }
  }

  function render() {
    const mp = document.getElementById("machinePills");
    mp.innerHTML = "";
    for (const m of state.machines) {
      const b = document.createElement("button");
      b.className =
        "pill-btn" + (m.id === state.activeMachine ? " active" : "");
      b.textContent = m.label;
      b.onclick = () => {
        state.activeMachine = m.id;
        const first = state.projects.find((p) => p.machine === m.id);
        if (first) {
          state.activeProject = first.id;
          state.activeView = first.views[0];
          ensureFocusInActiveView(first);
        }
        render();
      };
      mp.appendChild(b);
    }

    const proj = currentProject();
    ensureFocusInActiveView(proj);

    const vt = document.getElementById("viewTabs");
    vt.innerHTML = "";
    if (proj) {
      for (const v of proj.views) {
        const b = document.createElement("button");
        b.className = "pill-btn" + (v === state.activeView ? " active" : "");
        b.textContent = v;
        b.onclick = () => {
          state.activeView = v;
          ensureFocusInActiveView(proj);
          render();
        };
        vt.appendChild(b);
      }
    }

    let needsCount = 0;
    for (const p of state.projects) {
      for (const pn of p.panes) {
        if (pn.agentLabel === "needs_you") needsCount++;
      }
    }
    const badge = document.getElementById("needsYouBadge");
    if (needsCount > 0) {
      badge.className = "attention-pill";
      badge.textContent = `▲ ${needsCount} NeedsYou`;
    } else {
      badge.className = "attention-pill clear";
      badge.textContent = "✓ All Agents Nominal";
    }

    const pt = document.getElementById("projectTree");
    pt.innerHTML = "";
    for (const p of state.projects) {
      const card = document.createElement("div");
      card.className =
        "project-card" + (p.id === state.activeProject ? " active" : "");
      const title = document.createElement("div");
      title.className = "project-title";
      title.innerHTML = `<span>${p.name}</span><span style="color:var(--muted);font-size:11px">@${p.machine}</span>`;
      card.onclick = () => {
        state.activeProject = p.id;
        state.activeMachine = p.machine;
        state.activeView = p.views[0];
        ensureFocusInActiveView(p);
        render();
      };
      card.appendChild(title);
      for (const pn of p.panes) {
        const row = document.createElement("div");
        row.className =
          "pane-row" + (pn.id === state.focusedPane ? " focused" : "");
        row.innerHTML = `<span>● pane-${pn.id} · ${pn.agentName} <small style="color:var(--muted)">[${pn.view || "main"}]</small></span><span>${pn.agentLabel}</span>`;
        row.onclick = (e) => {
          e.stopPropagation();
          state.activeProject = p.id;
          state.activeMachine = p.machine;
          state.activeView = pn.view || p.views[0] || "main";
          state.focusedPane = pn.id;
          render();
        };
        card.appendChild(row);
      }
      pt.appendChild(card);
    }

    renderParkList();

    document.getElementById("activeCrumb").textContent = proj
      ? `${proj.name} · view:${state.activeView} · layout:${state.layout}`
      : "";

    const grid = document.getElementById("paneGrid");
    grid.innerHTML = "";
    if (proj) {
      let panes = panesInActiveView(proj);
      if (state.layout === "focus") {
        const focused = panes.filter((p) => p.id === state.focusedPane);
        panes = focused.length > 0 ? focused : panes.slice(0, 1);
      }
      for (const pn of panes) {
        const card = document.createElement("div");
        card.className =
          "pane-card" +
          (pn.id === state.focusedPane ? " focused" : "") +
          (pn.agentLabel === "needs_you" ? " needs-you" : "");
        card.onclick = (e) => {
          if (e.target && e.target.tagName === "INPUT") return;
          if (state.focusedPane !== pn.id) {
            state.focusedPane = pn.id;
            render();
          }
        };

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
        card.appendChild(head);

        const body = document.createElement("div");
        body.className = "term-body";
        body.textContent = pn.lines.join("\n");
        card.appendChild(body);

        if (pn.agentLabel === "needs_you" && pn.prompt) {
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
          card.appendChild(banner);
        }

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
        card.appendChild(inputRow);
        grid.appendChild(card);
      }
    }

    const wl = document.getElementById("wireLog");
    wl.innerHTML = state.wireEvents
      .map(
        (e) =>
          `<div class="wire-entry"><span><strong>${e.dir}</strong> Op ${e.op} (${OP_NAMES[e.op] || e.op})</span><span>${e.note} · ${e.bytes}B</span></div>`
      )
      .join("");
  }

  const PALETTE_ACTIONS = [
    { label: "Split Active Pane Right (%)", run: () => splitPane("LeftRight") },
    { label: "Split Active Pane Down (\")", run: () => splitPane("TopBottom") },
    { label: "Park Active Pane (8s Undo)", run: () => parkPane(state.focusedPane) },
    {
      label: "Restore Latest Parked Subtree",
      run: () => state.parks[0] && restorePark(state.parks[state.parks.length - 1].parkID),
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
    const modal = document.getElementById("paletteModal");
    const inp = document.getElementById("paletteInput");
    modal.classList.remove("hidden");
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

  document.querySelectorAll("#layoutSwitcher button").forEach((b) => {
    b.onclick = () => setLayout(b.dataset.layout);
  });
  document.getElementById("themeSelect").onchange = (e) => setTheme(e.target.value);
  document.getElementById("splitRightBtn").onclick = () => splitPane("LeftRight");
  document.getElementById("splitDownBtn").onclick = () => splitPane("TopBottom");
  document.getElementById("simPromptBtn").onclick = simulatePrompt;
  document.getElementById("openPaletteBtn").onclick = openPalette;
  document.getElementById("newProjectBtn").onclick = () => {
    const id = state.nextID++;
    const paneID = state.nextID++;
    state.projects.push({
      id,
      machine: state.activeMachine,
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
    });
    state.activeProject = id;
    state.activeView = "main";
    state.focusedPane = paneID;
    logWire("C→H", 10, 58, `Open /workspace/worktree-${id}`);
    render();
  };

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
    document.getElementById("hexInput").value = SAMPLE_FRAMES[key];
    decodeHexFrame();
  };
  document.getElementById("hexInput").oninput = decodeHexFrame;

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

  document.getElementById("hexInput").value = SAMPLE_FRAMES.hello;
  setLayout("studio");
  setTheme("obsidian");
  decodeHexFrame();
})();
