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

  function createInitialState() {
    return {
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
  }

  function buildDecodedFrameHTML(rawHex) {
    if (rawHex.length < 48 || rawHex.length % 2 !== 0) {
      return '<div class="field-row"><span>Error</span><span>Need >= 24-byte v1 header (48 hex chars)</span></div>';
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

    return [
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

  function decodeHexFrame() {
    const rawHex = document
      .getElementById("hexInput")
      .value.replace(/[^0-9a-fA-F]/g, "");
    document.getElementById("decodedFields").innerHTML =
      buildDecodedFrameHTML(rawHex);
  }

  function renderThemeExport(themeName) {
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
    grid.innerHTML = "";
    const lines = [`# drher theme: ${themeName}`];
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

  const store = { current: createInitialState() };

  window.DrherWireStudio = {
    OP_NAMES,
    SAMPLE_FRAMES,
    getState: () => store.current,
    decodeHexFrame,
    renderThemeExport,
  };
})();
