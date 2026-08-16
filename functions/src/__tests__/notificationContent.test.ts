import { describe, expect, it } from "vitest";

import { daysFromNotificationType, notificationContentFor } from "../notificationContent";

describe("notificationContentFor", () => {
  it("ürün adı ve gün sayısını gövdeye yazar", () => {
    const { title, body } = notificationContentFor("MacBook Air M3", 30);
    expect(title).toBe("Garanti bitiyor ⏳");
    expect(body).toBe("MacBook Air M3 garantisi 30 gün sonra sona eriyor");
  });
});

describe("daysFromNotificationType", () => {
  it("warranty_60 -> 60 döner", () => {
    expect(daysFromNotificationType("warranty_60")).toBe(60);
  });

  it("warranty_7 -> 7 döner", () => {
    expect(daysFromNotificationType("warranty_7")).toBe(7);
  });

  it("tanınmayan bir tip için null döner", () => {
    expect(daysFromNotificationType("something_else")).toBeNull();
    expect(daysFromNotificationType(undefined)).toBeNull();
  });
});
