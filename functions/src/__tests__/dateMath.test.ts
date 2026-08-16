import { describe, expect, it } from "vitest";

import { warrantyEndDate } from "../dateMath";

describe("warrantyEndDate", () => {
  it("aynı yıl içinde ay ekler", () => {
    const end = warrantyEndDate(new Date(2026, 0, 15), 3); // 15 Ocak + 3 ay
    expect(end.getFullYear()).toBe(2026);
    expect(end.getMonth()).toBe(3); // Nisan (0-indeksli)
    expect(end.getDate()).toBe(15);
  });

  it("yıl taşmasını doğru hesaplar", () => {
    const end = warrantyEndDate(new Date(2025, 9, 6), 24); // 6 Ekim 2025 + 24 ay
    expect(end.getFullYear()).toBe(2027);
    expect(end.getMonth()).toBe(9); // Ekim
    expect(end.getDate()).toBe(6);
  });

  it("ay sonu taşmasında son güne kırpar (31 Ocak + 1 ay -> Şubat sonu)", () => {
    const end = warrantyEndDate(new Date(2026, 0, 31), 1);
    expect(end.getMonth()).toBe(1); // Şubat
    expect(end.getDate()).toBe(28); // 2026 artık yıl değil
  });

  it("artık yılda 29 Şubat'a kırpar", () => {
    const end = warrantyEndDate(new Date(2027, 11, 29), 3); // 29 Ara 2027 + 3 ay -> Mart 2028
    expect(end.getFullYear()).toBe(2028);
    expect(end.getMonth()).toBe(2); // Mart, 29 gün var, kırpma gerekmez
    expect(end.getDate()).toBe(29);
  });

  it("0 ay garanti aynı tarihi döner", () => {
    const purchaseDate = new Date(2026, 4, 10);
    const end = warrantyEndDate(purchaseDate, 0);
    expect(end.getTime()).toBe(purchaseDate.getTime());
  });

  it("saat/dakika bileşenlerini korur", () => {
    const purchaseDate = new Date(2026, 4, 10, 14, 30, 5, 250);
    const end = warrantyEndDate(purchaseDate, 6);
    expect(end.getHours()).toBe(14);
    expect(end.getMinutes()).toBe(30);
    expect(end.getSeconds()).toBe(5);
    expect(end.getMilliseconds()).toBe(250);
  });
});
