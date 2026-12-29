const CONTEXT_USAGE_PATTERN = /Ctx\s+\[[^\]]+\]\s+(\d+)%/;
const HEARTBEAT_MS = 10_000;
const ROWS_POLL_MS = 5_000;
const FALLBACK_POLL_MS = 10_000;

const parseContextUsage = (lines) => {
  if (!Array.isArray(lines)) return null;
  for (let index = lines.length - 1; index >= 0; index -= 1) {
    const match = CONTEXT_USAGE_PATTERN.exec(lines[index] ?? "");
    if (match) {
      const value = Number.parseInt(match[1], 10);
      return Math.min(100, Math.max(0, value));
    }
  }
  return null;
};

const parseContextUsageFromText = (text) => {
  if (typeof text !== "string" || text.length === 0) return null;
  return parseContextUsage(text.split(/\r?\n/));
};

const describeAgent = (agent, contextUsage) => ({
  address: agent.address,
  status: agent.status,
  since: agent.since,
  seq: agent.seq,
  spaceName: agent.space_name,
  tabName: agent.tab_name,
  programName: agent.program.name,
  title: agent.title,
  focused: agent.focused,
  contextUsage,
});

const describeState = ({ window, focused, agents }, resolveContextUsage) => ({
  window: { active: window?.active ?? false, visible: window?.visible ?? false },
  focused: { agent: focused?.agent ?? null, terminal: focused?.terminal ?? null, space: focused?.space ?? null },
  agents: agents.map((agent) => describeAgent(agent, resolveContextUsage(agent))),
});

export const createPublisher = ({ post, now, readRows, readFallback } = {}) => {
  let lastPublished = null;
  let lastPublishedAt = 0;
  let latestHerdr = null;
  const cache = new Map();

  const evictMissing = (agents) => {
    const present = new Set(agents.map((agent) => agent.address));
    for (const address of cache.keys()) {
      if (!present.has(address)) {
        cache.delete(address);
      }
    }
  };

  const entryFor = (address) => {
    let entry = cache.get(address);
    if (!entry) {
      entry = {
        value: null,
        lastRowsAt: -Infinity,
        lastFallbackAt: -Infinity,
        hasAttachedView: true,
        inFlight: false,
      };
      cache.set(address, entry);
    }
    return entry;
  };

  const scheduleFallback = (address, entry, sentAt) => {
    if (typeof readFallback !== "function") return;
    if (entry.inFlight || sentAt - entry.lastFallbackAt < FALLBACK_POLL_MS) return;
    entry.inFlight = true;
    entry.lastFallbackAt = sentAt;
    Promise.resolve()
      .then(() => readFallback(address))
      .then((output) => {
        if (cache.get(address) !== entry) return;
        const parsed = parseContextUsageFromText(output);
        if (parsed !== null && parsed !== entry.value) {
          entry.value = parsed;
          if (latestHerdr) {
            return publisher.observe(latestHerdr);
          }
        }
        return undefined;
      })
      .catch(() => {
        void 0;
      })
      .finally(() => {
        entry.inFlight = false;
        entry.lastFallbackAt = now();
      });
  };

  const resolveContextUsage = (agent, sentAt) => {
    if (agent.status === "idle") return null;
    const entry = entryFor(agent.address);
    if (typeof readRows === "function") {
      if (sentAt - entry.lastRowsAt >= ROWS_POLL_MS) {
        entry.lastRowsAt = sentAt;
        const rows = readRows(agent.address);
        if (rows !== null) {
          entry.hasAttachedView = true;
          const parsed = parseContextUsage(rows);
          if (parsed !== null) {
            entry.value = parsed;
          }
          return entry.value;
        }
        entry.hasAttachedView = false;
      }
      if (!entry.hasAttachedView) {
        scheduleFallback(agent.address, entry, sentAt);
      }
      return entry.value;
    }
    scheduleFallback(agent.address, entry, sentAt);
    return entry.value;
  };

  const publisher = {
    async observe(herdr) {
      latestHerdr = herdr;
      const sentAt = now();
      evictMissing(herdr.agents);
      const state = describeState(herdr, (agent) => resolveContextUsage(agent, sentAt));
      const serialized = JSON.stringify(state);
      const heartbeatDue = sentAt - lastPublishedAt >= HEARTBEAT_MS;
      if (serialized === lastPublished && !heartbeatDue) return;
      lastPublished = serialized;
      lastPublishedAt = sentAt;
      try {
        await post({ sentAt, ...state });
      } catch {
        void 0;
      }
    },
  };

  return publisher;
};
