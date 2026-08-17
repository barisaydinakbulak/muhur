import { describe, expect, it } from "vitest";

import { daysFromNotificationType, notificationContentFor } from "../notificationContent";

describe("notificationContentFor", () => {
  it("60 gün eşiğinde ücretsiz onarım hakkını hatırlatır", () => {
    const { title, body } = notificationContentFor("MacBook Air M3", 60);
    expect(title).toBe("Garantiye 60 gün kaldı");
    expect(body).toContain("MacBook Air M3");
    expect(body).toContain("ücretsiz onarım");
  });

  it("30 gün eşiğinde yetkili servise başvurmayı önerir", () => {
    const { title, body } = notificationContentFor("Bosch Bulaşık Makinesi", 30);
    expect(title).toBe("Garantiye 30 gün kaldı");
    expect(body).toContain("Bosch Bulaşık Makinesi");
    expect(body).toContain("yetkili servis");
  });

  it("7 gün eşiğinde aciliyet tonu kullanır", () => {
    const { title, body } = notificationContentFor("Dyson V15", 7);
    expect(title).toBe("Garantiye 7 gün kaldı ⏳");
    expect(body).toContain("Dyson V15");
    expect(body).toContain("bu hafta");
  });

  it("eşik dışı gün sayısında genel metne düşer", () => {
    const { title, body } = notificationContentFor("MacBook Air M3", 45);
    expect(title).toBe("Garanti bitiyor ⏳");
    expect(body).toBe("MacBook Air M3 garantisi 45 gün sonra sona eriyor");
  });

  it("ürün adı boşsa gövde kopuk cümleyle başlamaz", () => {
    const { body } = notificationContentFor("   ", 60);
    expect(body.startsWith("Kayıtlı ürünün")).toBe(true);
  });

  it("bildirim gövdeleri tek satır bildirimde okunabilir uzunlukta kalır", () => {
    for (const gun of [60, 30, 7]) {
      const { title, body } = notificationContentFor("Samsung Galaxy S25 Ultra", gun);
      expect(title.length).toBeLessThanOrEqual(40);
      expect(body.length).toBeLessThanOrEqual(120);
    }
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
