import posthog from "posthog-js";
import { postHogConfig } from "@/config/site";

if (process.env.NODE_ENV === "production") {
  posthog.init(postHogConfig.token, {
    api_host: postHogConfig.host,
    defaults: postHogConfig.defaults,
    // No cookies or local storage: the privacy policy (app/privacy/page.tsx) promises it. Change both together.
    persistence: "memory",
    disable_session_recording: true,
  });
}
