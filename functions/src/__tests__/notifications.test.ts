import { describe, expect, it } from "vitest";

import { computeScheduledNotifications } from "../notifications";

const DAY_MS = 24 * 60 * 60 * 1000;

describe("computeScheduledNotifications", () => {
  it("garanti bitişinden 60/30/7 gün önceki tarihleri üretir", () => {
    const now = new Date(2026, 0, 1);
    const end = new Date(2026, 5, 1); // now'dan çok uzakta, hepsi gelecekte
    const planned = computeScheduledNotifications(end, now);

    expect(planned.map((p) => p.days)).toEqual([60, 30, 7]);
    expect(planned.map((p) => p.type)).toEqual([
      "warranty_60",
      "warranty_30",
      "warranty_7",
    ]);
    expect(planned[0].scheduledFor.getTime()).toBe(end.getTime() - 60 * DAY_MS);
    expect(planned[1].scheduledFor.getTime()).toBe(end.getTime() - 30 * DAY_MS);
    expect(planned[2].scheduledFor.getTime()).toBe(end.getTime() - 7 * DAY_MS);
  });

  it("geçmişte kalan (now'dan önceki/eşit) bildirimleri eler", () => {
    const now = new Date(2026, 0, 1);
    // Bitiş 20 gün sonra: 60 ve 30 günlük eşikler artık geçmişte kaldı,
    // yalnız 7 günlük gelecekte.
    const end = new Date(now.getTime() + 20 * DAY_MS);
    const planned = computeScheduledNotifications(end, now);

    expect(planned.map((p) => p.days)).toEqual([7]);
  });

  it("garanti çoktan bitmişse hiçbir bildirim üretmez", () => {
    const now = new Date(2026, 0, 1);
    const end = new Date(2025, 0, 1);
    const planned = computeScheduledNotifications(end, now);

    expect(planned).toEqual([]);
  });

  it("notificationPrefs ile kapatılmış tipleri hesaba katmaz", () => {
    const now = new Date(2026, 0, 1);
    const end = new Date(2026, 5, 1);
    const planned = computeScheduledNotifications(end, now, { d60: false, d7: false });

    expect(planned.map((p) => p.days)).toEqual([30]);
  });

  it("prefs eksik bir anahtar için varsayılan olarak açık kabul eder", () => {
    const now = new Date(2026, 0, 1);
    const end = new Date(2026, 5, 1);
    const planned = computeScheduledNotifications(end, now, { d30: false });

    expect(planned.map((p) => p.days)).toEqual([60, 7]);
  });
});
