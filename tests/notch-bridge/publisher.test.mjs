import test from "node:test";
import assert from "node:assert/strict";
import { setImmediate } from "node:timers/promises";
import { createPublisher } from "../../mods/notch-bridge/publisher.js";

const claude = {
  address: "work-air/t7",
  pane: "p1",
  space: "work-air/sp1",
  space_name: "api",
  tab: "work-air/tb1",
  tab_index: 1,
  tab_name: "fix login",
  status: "blocked",
  since: 1766900000000,
  app: "claude-code",
  program: { key: "claude", name: "Claude Code", icon: null, tint: false, tile: null, color: null, shell: false, agent: true },
  title: "Approve edit?",
  pane_name: null,
  seq: 42,
  pinned: false,
  focused: true,
};

const herdr = (overrides = {}) => ({
  window: { platform: "macos", titlebar: "none", buttons: false, maximized: false, fullscreen: false, active: true, visible: true },
  focused: { space: "work-air/sp1", tab: "work-air/tb1", pane: "p1", terminal: "work-air/t7", shown: null, agent: "work-air/t7", cwd: "/src/api", selection: null },
  agents: [claude],
  ...overrides,
});

const harness = (deliver = async () => {}, extra = {}) => {
  const posted = [];
  const clock = { ms: 1766900005000 };
  const publisher = createPublisher({
    now: () => clock.ms,
    post: (snapshot) => {
      posted.push(snapshot);
      return deliver(snapshot);
    },
    ...extra,
  });
  return { posted, clock, publisher };
};

test("publishes a flat snapshot of agents, window and focus", () => {
  const { posted, publisher } = harness();

  publisher.observe(herdr());

  assert.deepEqual(posted, [{
    sentAt: 1766900005000,
    window: { active: true, visible: true },
    focused: { agent: "work-air/t7", terminal: "work-air/t7", space: "work-air/sp1" },
    agents: [{
      address: "work-air/t7",
      status: "blocked",
      since: 1766900000000,
      seq: 42,
      spaceName: "api",
      tabName: "fix login",
      programName: "Claude Code",
      title: "Approve edit?",
      focused: true,
      contextUsage: null,
    }],
  }]);
});

test("reports an inactive window and empty focus when Herdr has neither", () => {
  const { posted, publisher } = harness();

  publisher.observe(herdr({ window: null, focused: null, agents: [] }));

  assert.deepEqual(posted, [{
    sentAt: 1766900005000,
    window: { active: false, visible: false },
    focused: { agent: null, terminal: null, space: null },
    agents: [],
  }]);
});

test("stays quiet while the published state is unchanged", () => {
  const { posted, clock, publisher } = harness();

  publisher.observe(herdr());
  clock.ms += 1000;
  publisher.observe(herdr({ agents: [{ ...claude, pinned: true }] }));

  assert.equal(posted.length, 1);
});

test("repeats an unchanged state as a heartbeat every ten seconds", () => {
  const { posted, clock, publisher } = harness();

  publisher.observe(herdr());
  clock.ms = 1766900014999;
  publisher.observe(herdr());
  clock.ms = 1766900015000;
  publisher.observe(herdr());
  clock.ms = 1766900016000;
  publisher.observe(herdr());

  assert.deepEqual(posted.map((snapshot) => snapshot.sentAt), [1766900005000, 1766900015000]);
});

test("survives an unreachable notch and delivers the state once it returns", async () => {
  const reachable = { value: false };
  const received = [];
  const { clock, publisher } = harness(async (snapshot) => {
    if (!reachable.value) throw new Error("connection refused");
    received.push(snapshot);
  });

  await publisher.observe(herdr());
  reachable.value = true;
  clock.ms += 10_000;
  await publisher.observe(herdr());

  assert.deepEqual(received.map((snapshot) => snapshot.agents[0].status), ["blocked"]);
});

test("parses contextUsage bottom-up from attached terminal rows across agy, claude, and codex formats", () => {
  const readCalls = [];
  const rowsByAddress = {
    "local/t1": [
      "Working on task...",
      "Gemini Neon - medium   Ctx [#---------] 9%   5h [##--------] 20%",
    ],
    "work-rog/t9": [
      "Earlier note: Ctx [##########] 99%",
      "Opus 5.6 - high   Ctx [####------] 44%   7d [###-------] 31%",
    ],
    "local/t2": [
      "Transcript quoted Ctx [#####-----] 55%",
      "gpt-5.4 - high   Ctx [##--------] 18%",
    ],
    "local/t3": [
      "gpt-5.4 - high",
      "Ready for prompt",
    ],
  };
  const { posted, publisher } = harness(async () => {}, {
    readRows: (address) => {
      readCalls.push(address);
      return rowsByAddress[address] ?? null;
    },
  });

  publisher.observe(herdr({
    agents: [
      { ...claude, address: "local/t1", status: "working" },
      { ...claude, address: "work-rog/t9", status: "blocked" },
      { ...claude, address: "local/t2", status: "done" },
      { ...claude, address: "local/t3", status: "working" },
      { ...claude, address: "local/t-idle", status: "idle" },
    ],
  }));

  assert.deepEqual(
    posted[0].agents.map((agent) => [agent.address, agent.contextUsage]),
    [
      ["local/t1", 9],
      ["work-rog/t9", 44],
      ["local/t2", 18],
      ["local/t3", null],
      ["local/t-idle", null],
    ],
  );
  assert.deepEqual(readCalls, ["local/t1", "work-rog/t9", "local/t2", "local/t3"]);
});

test("throttles attached row reads to five seconds, keeps sticky cache on redraws, publishes changes immediately, and evicts removed agents", () => {
  let readCalls = 0;
  let currentRows = ["Ctx [#---------] 12%"];
  const { posted, clock, publisher } = harness(async () => {}, {
    readRows: () => {
      readCalls += 1;
      return currentRows;
    },
  });

  publisher.observe(herdr({ agents: [{ ...claude, address: "local/t1", status: "working" }] }));
  assert.equal(readCalls, 1);
  assert.equal(posted.length, 1);
  assert.equal(posted[0].agents[0].contextUsage, 12);

  clock.ms += 4_999;
  currentRows = ["Ctx [##--------] 21%"];
  publisher.observe(herdr({ agents: [{ ...claude, address: "local/t1", status: "working" }] }));
  assert.equal(readCalls, 1);
  assert.equal(posted.length, 1);

  clock.ms += 1;
  publisher.observe(herdr({ agents: [{ ...claude, address: "local/t1", status: "working" }] }));
  assert.equal(readCalls, 2);
  assert.equal(posted.length, 2);
  assert.equal(posted[1].agents[0].contextUsage, 21);

  clock.ms += 5_000;
  currentRows = ["Compacting conversation..."];
  publisher.observe(herdr({ agents: [{ ...claude, address: "local/t1", status: "working" }] }));
  assert.equal(readCalls, 3);
  assert.equal(posted.length, 2);

  clock.ms += 5_000;
  publisher.observe(herdr({ agents: [] }));
  assert.equal(posted.length, 3);

  clock.ms += 1_000;
  currentRows = ["Fresh terminal without status line"];
  publisher.observe(herdr({ agents: [{ ...claude, address: "local/t1", status: "working" }] }));
  assert.equal(readCalls, 4);
  assert.equal(posted.length, 4);
  assert.equal(posted[3].agents[0].contextUsage, null);
});

test("falls back to async screen reads every ten seconds without overlapping in-flight requests and publishes new values promptly", async () => {
  const pending = [];
  const { posted, clock, publisher } = harness(async () => {}, {
    readRows: () => null,
    readFallback: (address) =>
      new Promise((resolve) => {
        pending.push({ address, resolve });
      }),
  });

  const snapshot = herdr({ agents: [{ ...claude, address: "work-rog/t9", status: "working" }] });
  await publisher.observe(snapshot);
  assert.equal(pending.length, 1);
  assert.equal(posted.length, 1);
  assert.equal(posted[0].agents[0].contextUsage, null);

  clock.ms += 10_000;
  await publisher.observe(snapshot);
  assert.equal(pending.length, 1);

  pending[0].resolve("Earlier text\nOpus 5.6 - high   Ctx [###-------] 26%   7d [##--------] 20%\n");
  await setImmediate();

  assert.equal(posted.length, 3);
  assert.equal(posted[2].agents[0].contextUsage, 26);

  clock.ms += 9_999;
  await publisher.observe(snapshot);
  assert.equal(pending.length, 1);

  clock.ms += 1;
  await publisher.observe(snapshot);
  assert.equal(pending.length, 2);
});
