import { describe, expect, it } from "vitest";

import {
  PRO_ENTITLEMENT_ID,
  RC_ANONYMOUS_PREFIX,
  decideProStatus,
  resolveFirebaseUid,
  shouldApplyEvent,
  verifyRevenueCatAuthHeader,
} from "../revenueCatWebhookCore";

describe("verifyRevenueCatAuthHeader", () => {
  const secret = "cok-gizli-webhook-degeri";

  it("birebir eşleşen header'ı kabul eder", () => {
    expect(verifyRevenueCatAuthHeader(secret, secret)).toBe(true);
  });

  it("'Bearer ' önekli header'ı kabul eder", () => {
    expect(verifyRevenueCatAuthHeader(`Bearer ${secret}`, secret)).toBe(true);
  });

  it("yanlış secret'ı reddeder", () => {
    expect(verifyRevenueCatAuthHeader("yanlis-deger-ayni-uzunlukt", secret)).toBe(
      false
    );
  });

  it("farklı uzunluktaki header'ı reddeder (timingSafeEqual patlamadan)", () => {
    expect(verifyRevenueCatAuthHeader("kisa", secret)).toBe(false);
  });

  it("boş/eksik header ya da secret'ta false döner", () => {
    expect(verifyRevenueCatAuthHeader(undefined, secret)).toBe(false);
    expect(verifyRevenueCatAuthHeader(null, secret)).toBe(false);
    expect(verifyRevenueCatAuthHeader("", secret)).toBe(false);
    expect(verifyRevenueCatAuthHeader(secret, "")).toBe(false);
    expect(verifyRevenueCatAuthHeader(secret, undefined)).toBe(false);
  });

  it("yalnız 'Bearer ' (boş token) kabul edilmez", () => {
    expect(verifyRevenueCatAuthHeader("Bearer ", secret)).toBe(false);
  });
});

describe("resolveFirebaseUid", () => {
  const firebaseUid = "AbC123xyz456AbC123xyz456AbC1";

  it("app_user_id Firebase uid ise onu seçer", () => {
    expect(resolveFirebaseUid([firebaseUid])).toBe(firebaseUid);
  });

  it("RC anonim kimliğini atlar, alias'taki Firebase uid'ini seçer", () => {
    expect(
      resolveFirebaseUid([
        `${RC_ANONYMOUS_PREFIX}abcdef123456`,
        firebaseUid,
      ])
    ).toBe(firebaseUid);
  });

  it("tüm adaylar anonimse null döner", () => {
    expect(
      resolveFirebaseUid([
        `${RC_ANONYMOUS_PREFIX}aaa`,
        `${RC_ANONYMOUS_PREFIX}bbb`,
      ])
    ).toBeNull();
  });

  it("boş/tanımsız adayları atlar", () => {
    expect(resolveFirebaseUid([undefined, null, "  ", firebaseUid])).toBe(
      firebaseUid
    );
    expect(resolveFirebaseUid([])).toBeNull();
  });

  it("'/' içeren kimliği reddeder (Firestore yol enjeksiyonu)", () => {
    expect(resolveFirebaseUid(["kotu/../../yol"])).toBeNull();
    expect(resolveFirebaseUid(["users/baskasi"])).toBeNull();
  });

  it("baş/son boşluğu kırpar", () => {
    expect(resolveFirebaseUid([`  ${firebaseUid}  `])).toBe(firebaseUid);
  });
});

describe("decideProStatus", () => {
  const nowMs = 1_800_000_000_000;
  const future = nowMs + 30 * 24 * 60 * 60 * 1000;
  const past = nowMs - 1000;

  it("INITIAL_PURCHASE → true", () => {
    expect(
      decideProStatus({
        eventType: "INITIAL_PURCHASE",
        entitlementIds: [PRO_ENTITLEMENT_ID],
        expirationAtMs: future,
        nowMs,
      })
    ).toBe(true);
  });

  it("RENEWAL ve UNCANCELLATION → true", () => {
    expect(decideProStatus({ eventType: "RENEWAL", nowMs })).toBe(true);
    expect(decideProStatus({ eventType: "UNCANCELLATION", nowMs })).toBe(true);
  });

  it("EXPIRATION → false", () => {
    expect(
      decideProStatus({
        eventType: "EXPIRATION",
        entitlementIds: [PRO_ENTITLEMENT_ID],
        nowMs,
      })
    ).toBe(false);
  });

  it("CANCELLATION → null (entitlement dönem sonuna kadar aktif — ödeyen kullanıcı kilitlenmez)", () => {
    expect(
      decideProStatus({
        eventType: "CANCELLATION",
        entitlementIds: [PRO_ENTITLEMENT_ID],
        expirationAtMs: future,
        nowMs,
      })
    ).toBeNull();
  });

  it("BILLING_ISSUE ve TEST → null", () => {
    expect(decideProStatus({ eventType: "BILLING_ISSUE", nowMs })).toBeNull();
    expect(decideProStatus({ eventType: "TEST", nowMs })).toBeNull();
  });

  it("TRANSFER → null (çift yönlü güncelleme gerekir, tek yönlü yazılmaz)", () => {
    expect(decideProStatus({ eventType: "TRANSFER", nowMs })).toBeNull();
  });

  it("bilinmeyen/eksik event tipi → null", () => {
    expect(decideProStatus({ eventType: "YENI_BIR_SEY", nowMs })).toBeNull();
    expect(decideProStatus({ eventType: undefined, nowMs })).toBeNull();
  });

  it("başka bir entitlement'ın eventi Pro'ya dokunmaz", () => {
    expect(
      decideProStatus({
        eventType: "INITIAL_PURCHASE",
        entitlementIds: ["Baska Paket"],
        nowMs,
      })
    ).toBeNull();
    expect(
      decideProStatus({
        eventType: "EXPIRATION",
        entitlementIds: ["Baska Paket"],
        nowMs,
      })
    ).toBeNull();
  });

  it("entitlement_ids yok/boşsa tip haritasına göre devam eder", () => {
    expect(
      decideProStatus({ eventType: "INITIAL_PURCHASE", entitlementIds: null, nowMs })
    ).toBe(true);
    expect(
      decideProStatus({ eventType: "INITIAL_PURCHASE", entitlementIds: [], nowMs })
    ).toBe(true);
  });

  it("gecikmiş aktivasyon eventi: bitiş zamanı geçmişse false (bayat event Pro diriltemez)", () => {
    expect(
      decideProStatus({
        eventType: "INITIAL_PURCHASE",
        expirationAtMs: past,
        nowMs,
      })
    ).toBe(false);
    expect(
      decideProStatus({ eventType: "RENEWAL", expirationAtMs: nowMs, nowMs })
    ).toBe(false);
  });
});

describe("shouldApplyEvent", () => {
  it("kayıt yokken her event uygulanır", () => {
    expect(shouldApplyEvent(1000, undefined)).toBe(true);
    expect(shouldApplyEvent(undefined, null)).toBe(true);
  });

  it("daha yeni event uygulanır, eski event yenisini ezemez", () => {
    expect(shouldApplyEvent(2000, 1000)).toBe(true);
    expect(shouldApplyEvent(500, 1000)).toBe(false);
  });

  it("eşit damga uygulanır (yeniden teslim idempotent)", () => {
    expect(shouldApplyEvent(1000, 1000)).toBe(true);
  });

  it("damgasız event, kayıtlı damga varken uygulanmaz", () => {
    expect(shouldApplyEvent(undefined, 1000)).toBe(false);
  });
});
