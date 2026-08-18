import { describe, expect, it } from "vitest";

import {
  daysFromNotificationType,
  notificationContentFor,
  daysFromMaintenanceNotificationType,
  maintenanceNotificationContentFor,
} from "../notificationContent";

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

  it("REGRESYON: bir 'maintenance_*' tipini warranty_* sanıp eşleştirmez", () => {
    // Periyodik bakım bildirimi eklendikten sonra da garanti tip
    // ayrıştırıcısının ad alanı kapalı kalmalı — aksi halde sendDueNotifications
    // bir bakım bildirimine yanlışlıkla garanti metni yazardı.
    expect(daysFromNotificationType("maintenance_7")).toBeNull();
    expect(daysFromNotificationType("maintenance_0")).toBeNull();
  });
});

describe("maintenanceNotificationContentFor", () => {
  it("7 gün eşiğinde yaklaşan bakımı hatırlatır", () => {
    const { title, body } = maintenanceNotificationContentFor("Kombi", 7);
    expect(title).toBe("Periyodik bakım yaklaşıyor");
    expect(body).toContain("Kombi");
  });

  it("bakım tarihinde (0 gün) aksiyonlu metin kullanır", () => {
    const { title, body } = maintenanceNotificationContentFor("Kombi", 0);
    expect(title).toBe("Periyodik bakım zamanı geldi");
    expect(body).toContain("Kombi");
    expect(body).toContain("periyodik bakım zamanı geldi");
  });

  it("ürün adı boşsa gövde kopuk cümleyle başlamaz", () => {
    const { body } = maintenanceNotificationContentFor("   ", 0);
    expect(body.startsWith("Kayıtlı ürünün")).toBe(true);
  });

  it("bildirim gövdeleri tek satır bildirimde okunabilir uzunlukta kalır", () => {
    for (const gun of [7, 0]) {
      const { title, body } = maintenanceNotificationContentFor(
        "Samsung Galaxy S25 Ultra Klima Ünitesi",
        gun
      );
      expect(title.length).toBeLessThanOrEqual(40);
      expect(body.length).toBeLessThanOrEqual(120);
    }
  });
});

describe("daysFromMaintenanceNotificationType", () => {
  it("maintenance_7 -> 7 döner", () => {
    expect(daysFromMaintenanceNotificationType("maintenance_7")).toBe(7);
  });

  it("maintenance_0 -> 0 döner", () => {
    expect(daysFromMaintenanceNotificationType("maintenance_0")).toBe(0);
  });

  it("tanınmayan bir tip için null döner", () => {
    expect(daysFromMaintenanceNotificationType("something_else")).toBeNull();
    expect(daysFromMaintenanceNotificationType(undefined)).toBeNull();
  });

  it("REGRESYON: bir 'warranty_*' tipini maintenance_* sanıp eşleştirmez", () => {
    expect(daysFromMaintenanceNotificationType("warranty_60")).toBeNull();
    expect(daysFromMaintenanceNotificationType("warranty_30")).toBeNull();
    expect(daysFromMaintenanceNotificationType("warranty_7")).toBeNull();
  });
});

describe("maintenanceNotificationContentFor — adlandırılmış hatırlatıcı", () => {
  it("ad verilince başlık adı taşır, gövde ürünle bağlar (7 gün kala)", () => {
    const { title, body } = maintenanceNotificationContentFor(
      "Fiat Egea",
      7,
      "Muayene"
    );
    expect(title).toBe("Muayene yaklaşıyor");
    expect(body).toContain("Fiat Egea");
    expect(body).toContain("Muayene");
  });

  it("ad verilince gününde de adlandırılmış metin döner", () => {
    const { title, body } = maintenanceNotificationContentFor(
      "Vaillant Kombi",
      0,
      "Kombi bakımı"
    );
    expect(title).toBe("Kombi bakımı zamanı geldi");
    expect(body).toContain("Vaillant Kombi");
  });

  it("ad BOŞ/verilmemişse eski genel metinler DEĞİŞMEDEN döner — legacy kayıtların bildirimi aynı kalır", () => {
    expect(maintenanceNotificationContentFor("Kombi", 7)).toEqual(
      maintenanceNotificationContentFor("Kombi", 7, "")
    );
    expect(maintenanceNotificationContentFor("Kombi", 7, "   ").title).toBe(
      "Periyodik bakım yaklaşıyor"
    );
    expect(maintenanceNotificationContentFor("Kombi", 0, "").title).toBe(
      "Periyodik bakım zamanı geldi"
    );
  });
});
