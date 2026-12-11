// telemetry disabled on this machine: local-only stack, nothing phones home

/** Always opted out: this override replaces upstream PostHog tracking with a no-op. */
export function optedOut() {
  return true;
}

export async function track() {}

export function __anonymousIdForTest() {
  return "anon";
}

export function __resetTelemetryForTest() {}
