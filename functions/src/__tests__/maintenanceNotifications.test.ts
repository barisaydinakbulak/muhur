import { describe, expect, it } from "vitest";

import {
  MAX_MAINTENANCE_REMINDERS,
  computeScheduledMaintenanceNotifications,
  extractMaintenanceReminders,
  isMaintenanceEnabled,
  nextMaintenanceDate,
} from "../maintenanceNotifications";

const DAY_MS = 24 * 60 * 60 * 1000;

describe("isMaintenanceEnabled", () => {
  it("null/undefined için bakım kapalı kabul eder — hiçbir bildirim üretilmez", () => {
    expect(isMaintenanceEnabled(null)).toBe(false);
    expect(isMaintenanceEnabled(undefined)).toBe(false);
  });

  it("0 veya negatif ay için de kapalı kabul eder", () => {
    expect(isMaintenanceEnabled(0)).toBe(false);
    expect(isMaintenanceEnabled(-6)).toBe(false);
  });

  it("string gibi geçersiz tipler için kapalı kabul eder", () => {
    expect(isMaintenanceEnabled("12")).toBe(false);
  });

  it("pozitif bir sayı için açık kabul eder", () => {
    expect(isMaintenanceEnabled(6)).toBe(true);
    expect(isMaintenanceEnabled(12)).toBe(true);
    expect(isMaintenanceEnabled(24)).toBe(true);
  });
});

describe("nextMaintenanceDate", () => {
  it("lastMaintenanceAt null iken (hiç bakım yapılmadı) purchaseDate tabanından hesaplar", () => {
    const purchaseDate = new Date(2026, 0, 10); // 10 Ocak 2026
    const due = nextMaintenanceDate(purchaseDate, 6, null);
    expect(due.getFullYear()).toBe(2026);
    expect(due.getMonth()).toBe(6); // Temmuz
    expect(due.getDate()).toBe(10);
  });

  it("lastMaintenanceAt varsa taban ondan hesaplanır (purchaseDate DEĞİL)", () => {
    const purchaseDate = new Date(2020, 0, 1);
    const lastMaintenanceAt = new Date(2026, 2, 1); // 1 Mart 2026
    const due = nextMaintenanceDate(purchaseDate, 6, lastMaintenanceAt);
    expect(due.getFullYear()).toBe(2026);
    expect(due.getMonth()).toBe(8); // Eylül
    expect(due.getDate()).toBe(1);
  });

  it("ay sonu taşmasında son güne kırpar (31 Ocak + 1 ay -> Şubat sonu)", () => {
    const due = nextMaintenanceDate(new Date(2026, 0, 31), 1, null);
    expect(due.getMonth()).toBe(1);
    expect(due.getDate()).toBe(28);
  });
});

describe("computeScheduledMaintenanceNotifications", () => {
  it("bakım tarihinden 7 gün önce ve bakım tarihinin kendisi için bildirim üretir", () => {
    const now = new Date(2026, 0, 1);
    const dueDate = new Date(2026, 5, 1); // now'dan çok uzakta, ikisi de gelecekte
    const planned = computeScheduledMaintenanceNotifications(dueDate, now);

    expect(planned.map((p) => p.days)).toEqual([7, 0]);
    expect(planned.map((p) => p.type)).toEqual(["maintenance_7", "maintenance_0"]);
    expect(planned[0].scheduledFor.getTime()).toBe(dueDate.getTime() - 7 * DAY_MS);
    expect(planned[1].scheduledFor.getTime()).toBe(dueDate.getTime());
  });

  it("yalnız 7-gün eşiği gelecekteyse (bakım tarihine 3 gün kala) yalnız onu üretir", () => {
    const now = new Date(2026, 0, 1);
    const dueDate = new Date(now.getTime() + 3 * DAY_MS);
    const planned = computeScheduledMaintenanceNotifications(dueDate, now);

    expect(planned.map((p) => p.days)).toEqual([0]);
  });

  it(
    "bakım tarihi çoktan geçmişse (ikisi de now'dan önce) hiçbir bildirim " +
      "üretmez — gecikmiş bakım için tekrar tekrar bildirim gitmesini önler",
    () => {
      const now = new Date(2026, 3, 1);
      const dueDate = new Date(2026, 0, 1); // 3 ay önce geçti
      const planned = computeScheduledMaintenanceNotifications(dueDate, now);

      expect(planned).toEqual([]);
    }
  );

  it(
    "onProductWritten ürünü yeniden yazdığında (ör. ilgisiz bir alan " +
      "değişince) geçmişte kalan eşikler ASLA yeniden üretilmez — daha önce " +
      "'sent' durumuna geçmiş bir bildirim bu fonksiyonun çıktısında tekrar " +
      "belirmez",
    () => {
      const now = new Date(2026, 0, 10); // tam bakım gününde
      const dueDate = new Date(2026, 0, 10);
      const planned = computeScheduledMaintenanceNotifications(dueDate, now);
      // scheduledFor === now olan (eşit) bir bildirim de "now'dan sonra"
      // sayılmaz — sınırda dahi tekrar üretmiyor.
      expect(planned).toEqual([]);
    }
  );
});

describe("extractMaintenanceReminders — geriye dönük uyum + doğrulama", () => {
  it("ESKİ tek-aralıklı şemayı adsız TEK hatırlatıcıya çevirir (id legacy) — mevcut üretim ürünleri", () => {
    const reminders = extractMaintenanceReminders({
      maintenanceIntervalMonths: 12,
      lastMaintenanceAt: "2026-02-01T00:00:00.000",
    });

    expect(reminders).toHaveLength(1);
    expect(reminders[0].id).toBe("legacy");
    expect(reminders[0].name).toBe("");
    expect(reminders[0].intervalMonths).toBe(12);
    expect(reminders[0].lastDoneAt?.getFullYear()).toBe(2026);
    expect(reminders[0].lastDoneAt?.getMonth()).toBe(1);
  });

  it("eski şemada bakım kapalıysa (alan yok/null/geçersiz) boş döner", () => {
    expect(extractMaintenanceReminders({})).toEqual([]);
    expect(
      extractMaintenanceReminders({ maintenanceIntervalMonths: null })
    ).toEqual([]);
    expect(
      extractMaintenanceReminders({ maintenanceIntervalMonths: 0 })
    ).toEqual([]);
    expect(
      extractMaintenanceReminders({ maintenanceIntervalMonths: "12" })
    ).toEqual([]);
  });

  it("YENİ dizi şemasını okur: her eleman kendi adı/aralığı/son tarihiyle döner", () => {
    const reminders = extractMaintenanceReminders({
      maintenanceReminders: [
        { id: "tpl_car_inspection", name: "Muayene", intervalMonths: 24, lastDoneAt: null },
        { id: "r_kasko", name: "Kasko", intervalMonths: 12, lastDoneAt: "2026-03-01T00:00:00.000" },
      ],
    });

    expect(reminders).toHaveLength(2);
    expect(reminders[0]).toMatchObject({ id: "tpl_car_inspection", name: "Muayene", intervalMonths: 24, lastDoneAt: null });
    expect(reminders[1].id).toBe("r_kasko");
    expect(reminders[1].lastDoneAt?.getMonth()).toBe(2);
  });

  it("dizi anahtarı VARSA (boş bile olsa) eski alanlar tamamen yok sayılır — tombstone çelişkisi imkânsız", () => {
    const reminders = extractMaintenanceReminders({
      maintenanceReminders: [],
      maintenanceIntervalMonths: 12,
      lastMaintenanceAt: "2026-02-01T00:00:00.000",
    });

    expect(reminders).toEqual([]);
  });

  it("geçersiz elemanları tek tek eler (aralık yok/negatif/tam sayı değil/absürt), geçerliler kalır", () => {
    const reminders = extractMaintenanceReminders({
      maintenanceReminders: [
        { id: "ok", name: "Kombi bakımı", intervalMonths: 12 },
        { id: "bad1", name: "aralık yok" },
        { id: "bad2", name: "negatif", intervalMonths: -6 },
        { id: "bad3", name: "ondalık", intervalMonths: 6.5 },
        { id: "bad4", name: "absürt", intervalMonths: 100000 },
        "map değil",
        null,
      ],
    });

    expect(reminders).toHaveLength(1);
    expect(reminders[0].id).toBe("ok");
  });

  it("SUNUCU üst sınırı: kurcalanmış istemci binlerce eleman yazsa da en fazla MAX_MAINTENANCE_REMINDERS işlenir", () => {
    const reminders = extractMaintenanceReminders({
      maintenanceReminders: Array.from({ length: 1000 }, (_, i) => ({
        id: `r${i}`,
        name: `R ${i}`,
        intervalMonths: 6,
      })),
    });

    expect(reminders).toHaveLength(MAX_MAINTENANCE_REMINDERS);
  });

  it("adı kırpar (80 karakter) ve string olmayan ad/id'yi boşa düşürür — FCM yükü ve bildirim belgesi sınırlı kalır", () => {
    const reminders = extractMaintenanceReminders({
      maintenanceReminders: [
        { id: "a", name: "x".repeat(300), intervalMonths: 6 },
        { id: 42, name: { evil: true }, intervalMonths: 6 },
      ],
    });

    expect(reminders[0].name).toHaveLength(80);
    expect(reminders[1].id).toBe("");
    expect(reminders[1].name).toBe("");
  });

  it("bozuk lastDoneAt tarihi null'a düşer, hatırlatıcı yine de işlenir", () => {
    const reminders = extractMaintenanceReminders({
      maintenanceReminders: [
        { id: "a", name: "Bakım", intervalMonths: 6, lastDoneAt: "bozuk" },
      ],
    });

    expect(reminders).toHaveLength(1);
    expect(reminders[0].lastDoneAt).toBeNull();
  });

  it("her hatırlatıcı için ayrı bildirim üretimi: iki hatırlatıcı x (7 gün kala + gününde) = 4 planlı bildirim", () => {
    const now = new Date(2026, 0, 1);
    const purchaseDate = new Date(2026, 0, 1);
    const reminders = extractMaintenanceReminders({
      maintenanceReminders: [
        { id: "a", name: "Muayene", intervalMonths: 24 },
        { id: "b", name: "Kasko", intervalMonths: 12 },
      ],
    });

    const planned = reminders.flatMap((r) =>
      computeScheduledMaintenanceNotifications(
        nextMaintenanceDate(purchaseDate, r.intervalMonths, r.lastDoneAt),
        now
      ).map((n) => ({ ...n, reminderId: r.id }))
    );

    expect(planned).toHaveLength(4);
    expect(planned.filter((p) => p.reminderId === "a")).toHaveLength(2);
    expect(planned.filter((p) => p.reminderId === "b")).toHaveLength(2);
    // Kasko (12 ay) bildirimleri Muayene'den (24 ay) önce vadelenir.
    const kasko7 = planned.find((p) => p.reminderId === "b" && p.days === 7)!;
    expect(kasko7.scheduledFor.getFullYear()).toBe(2026);
  });
});
