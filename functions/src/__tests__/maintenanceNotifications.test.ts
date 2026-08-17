import { describe, expect, it } from "vitest";

import {
  computeScheduledMaintenanceNotifications,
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
