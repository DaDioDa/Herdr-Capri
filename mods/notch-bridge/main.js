import { View, div } from "gpui-kit";
import { agents, checking, focused, hc, terminalRows, window } from "herdr";
import { createPublisher } from "./publisher.js";

const BRIDGE_PORT = 47821;
const NOTCH_STATE_URL = `http://127.0.0.1:${BRIDGE_PORT}/state`;
const REFRESH_MS = 1_000;
const TAIL_ROW_COUNT = 16;

const readHerdr = () => ({ window: window(), focused: focused(), agents: agents() });

const readTerminalLines = (address) => {
  const probe = terminalRows(address, 0, 1);
  if (!probe) return null;
  const from = Math.max(0, probe.total - TAIL_ROW_COUNT);
  const tail = terminalRows(address, from, TAIL_ROW_COUNT);
  if (!tail) return null;
  return tail.rows.map((row) => row.cells.map((cell) => cell.text).join(""));
};

const readFallbackScreen = async (address) => {
  const result = await hc(["read", "--lines", "0", address]);
  return result.code === 0 ? result.stdout : null;
};

const postToNotch = (snapshot) =>
  fetch(NOTCH_STATE_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(snapshot),
  });

export default class NotchBridge extends View {
  init(_props, cx) {
    if (checking()) return;
    this.publisher = createPublisher({
      post: postToNotch,
      now: Date.now,
      readRows: readTerminalLines,
      readFallback: readFallbackScreen,
    });
    cx.timer.every(REFRESH_MS, () => {
      this.publishCurrentState();
    });
  }

  publishCurrentState() {
    return this.publisher?.observe(readHerdr());
  }

  render(cx) {
    if (this.publisher) {
      cx.spawn(() => this.publishCurrentState());
    }
    return div();
  }
}
