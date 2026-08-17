import { describe, expect, it } from "vitest";

import { addMonthsClamped, warrantyEndDate } from "../dateMath";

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

// addMonthsClamped: warrantyEndDate ile AYNI ay-sonu kuralını uygulayan,
// periyodik bakım tarihi hesabı için eklenen YENİ/ayrı fonksiyon. warrantyEndDate
// yukarıdaki gövdesi hiç değişmeden bırakıldı — bu blok onu SINAMAZ, yalnız
// addMonthsClamped'in kendi doğruluğunu ispatlar (aynı vaka kümesiyle).
describe("addMonthsClamped", () => {
  it("aynı yıl içinde ay ekler", () => {
    const end = addMonthsClamped(new Date(2026, 0, 15), 3); // 15 Ocak + 3 ay
    expect(end.getFullYear()).toBe(2026);
    expect(end.getMonth()).toBe(3); // Nisan
    expect(end.getDate()).toBe(15);
  });

  it("yıl taşmasını doğru hesaplar", () => {
    const end = addMonthsClamped(new Date(2025, 9, 6), 24); // 6 Ekim 2025 + 24 ay
    expect(end.getFullYear()).toBe(2027);
    expect(end.getMonth()).toBe(9);
    expect(end.getDate()).toBe(6);
  });

  it("ay sonu taşmasında son güne kırpar (31 Ocak + 1 ay -> Şubat sonu)", () => {
    const end = addMonthsClamped(new Date(2026, 0, 31), 1);
    expect(end.getMonth()).toBe(1); // Şubat
    expect(end.getDate()).toBe(28); // 2026 artık yıl değil
  });

  it("artık yılda 29 Şubat'a kırpar", () => {
    const end = addMonthsClamped(new Date(2027, 11, 29), 3); // 29 Ara 2027 + 3 ay -> Mart 2028
    expect(end.getFullYear()).toBe(2028);
    expect(end.getMonth()).toBe(2);
    expect(end.getDate()).toBe(29);
  });

  it("0 ay aynı tarihi döner", () => {
    const date = new Date(2026, 4, 10);
    const end = addMonthsClamped(date, 0);
    expect(end.getTime()).toBe(date.getTime());
  });

  it("saat/dakika bileşenlerini korur", () => {
    const date = new Date(2026, 4, 10, 14, 30, 5, 250);
    const end = addMonthsClamped(date, 6);
    expect(end.getHours()).toBe(14);
    expect(end.getMinutes()).toBe(30);
    expect(end.getSeconds()).toBe(5);
    expect(end.getMilliseconds()).toBe(250);
  });

  it("warrantyEndDate ile aynı girdide birebir aynı sonucu üretir", () => {
    const cases: Array<[Date, number]> = [
      [new Date(2026, 0, 31), 1],
      [new Date(2025, 9, 6), 24],
      [new Date(2027, 11, 29), 3],
    ];
    for (const [date, months] of cases) {
      expect(addMonthsClamped(date, months).getTime()).toBe(
        warrantyEndDate(date, months).getTime()
      );
    }
  });
});
