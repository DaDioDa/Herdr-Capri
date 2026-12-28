import test from "node:test";
import assert from "node:assert/strict";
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

const harness = (deliver = async () => {}) => {
  const posted = [];
  const clock = { ms: 1766900005000 };
  const publisher = createPublisher({
    now: () => clock.ms,
    post: (snapshot) => {
      posted.push(snapshot);
      return deliver(snapshot);
    },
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
