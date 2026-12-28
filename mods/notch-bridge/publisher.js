const describeAgent = (agent) => ({
  address: agent.address,
  status: agent.status,
  since: agent.since,
  seq: agent.seq,
  spaceName: agent.space_name,
  tabName: agent.tab_name,
  programName: agent.program.name,
  title: agent.title,
  focused: agent.focused,
});

const describeState = ({ window, focused, agents }) => ({
  window: { active: window?.active ?? false, visible: window?.visible ?? false },
  focused: { agent: focused?.agent ?? null, terminal: focused?.terminal ?? null, space: focused?.space ?? null },
  agents: agents.map(describeAgent),
});

const HEARTBEAT_MS = 10_000;

export const createPublisher = ({ post, now }) => {
  let lastPublished = null;
  let lastPublishedAt = 0;

  return {
    async observe(herdr) {
      const state = describeState(herdr);
      const serialized = JSON.stringify(state);
      const sentAt = now();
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
};
