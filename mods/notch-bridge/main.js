import { View, div } from "gpui-kit";
import { agents, checking, focused, window } from "herdr";
import { createPublisher } from "./publisher.js";

const BRIDGE_PORT = 47821;
const NOTCH_STATE_URL = `http://127.0.0.1:${BRIDGE_PORT}/state`;
const REFRESH_MS = 1_000;

const readHerdr = () => ({ window: window(), focused: focused(), agents: agents() });

const postToNotch = (snapshot) =>
  fetch(NOTCH_STATE_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(snapshot),
  });

export default class NotchBridge extends View {
  init(_props, cx) {
    if (checking()) return;
    this.publisher = createPublisher({ post: postToNotch, now: Date.now });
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
