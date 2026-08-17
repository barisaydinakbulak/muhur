import { describe, expect, it } from "vitest";

import {
  DeleteAccountStepResult,
  allStepsOk,
  buildUserStoragePrefix,
} from "../deleteAccountCore";

describe("buildUserStoragePrefix", () => {
  it("users/{uid}/ biçiminde, SONDA `/` ile üretir", () => {
    expect(buildUserStoragePrefix("abc")).toBe("users/abc/");
  });

  it("sondaki `/` sayesinde başka bir uid'in prefix çakışmasını önler", () => {
    // `/` olmasaydı 'users/abc' prefix'i 'users/abc123/...' yolunu da
    // eşleştirip başka bir kullanıcının dosyasını silebilirdi.
    const prefix = buildUserStoragePrefix("abc");
    expect("users/abc123/receipts/x.jpg".startsWith(prefix)).toBe(false);
    expect("users/abc/receipts/x.jpg".startsWith(prefix)).toBe(true);
  });
});

describe("allStepsOk", () => {
  it("tüm adımlar başarılıysa true döner", () => {
    const steps: DeleteAccountStepResult[] = [
      { step: "storage", ok: true, count: 3 },
      { step: "firestore", ok: true },
      { step: "feedback", ok: true, count: 0 },
      { step: "auth", ok: true },
    ];
    expect(allStepsOk(steps)).toBe(true);
  });

  it("herhangi bir adım başarısızsa false döner", () => {
    const steps: DeleteAccountStepResult[] = [
      { step: "storage", ok: false, error: "network" },
      { step: "firestore", ok: true },
      { step: "feedback", ok: true, count: 0 },
      { step: "auth", ok: true },
    ];
    expect(allStepsOk(steps)).toBe(false);
  });

  it("boş liste için true döner (silinecek adım yok)", () => {
    expect(allStepsOk([])).toBe(true);
  });
});
