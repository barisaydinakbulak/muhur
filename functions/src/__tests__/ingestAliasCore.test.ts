import { describe, expect, it } from "vitest";

import {
  DEFAULT_INGEST_DOMAIN,
  INGEST_TOKEN_LENGTH,
  buildIngestAlias,
  generateIngestToken,
} from "../ingestAliasCore";

describe("generateIngestToken", () => {
  it(`${INGEST_TOKEN_LENGTH} karakter uzunluğunda üretir`, () => {
    expect(generateIngestToken()).toHaveLength(INGEST_TOKEN_LENGTH);
  });

  it("yalnızca karışabilecek karakterleri (0/O/1/l/I) DIŞLAYAN alfanümerik karakterler içerir", () => {
    const token = generateIngestToken();
    expect(token).toMatch(/^[A-Za-z0-9]+$/);
    expect(token).not.toMatch(/[0O1lI]/);
  });

  it("art arda üretilen tokenlar farklıdır (çakışma pratikte imkansız)", () => {
    const tokens = new Set(Array.from({ length: 50 }, () => generateIngestToken()));
    expect(tokens.size).toBe(50);
  });
});

describe("buildIngestAlias", () => {
  it("kasa-{token}@{domain} biçiminde üretir", () => {
    expect(buildIngestAlias("abc123XYZ0", "muhur.example")).toBe(
      "kasa-abc123XYZ0@muhur.example"
    );
  });

  it("varsayılan yer tutucu domain ile de çalışır", () => {
    expect(buildIngestAlias("tok", DEFAULT_INGEST_DOMAIN)).toBe(
      `kasa-tok@${DEFAULT_INGEST_DOMAIN}`
    );
  });
});
