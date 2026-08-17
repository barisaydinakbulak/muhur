import { describe, expect, it, vi } from "vitest";

import {
  DAILY_PLACES_SEARCH_LIMIT,
  NEARBY_SERVICES_CACHE_TTL_DAYS,
  NEARBY_SERVICES_TEXT_MAX_LENGTH,
  NearbyServiceResult,
  NearbyServicesCoreError,
  NearbyServicesDeps,
  PLACES_ATTRIBUTION,
  buildPlacesSearchQuery,
  buildServiceSearchCacheKey,
  callPlacesTextSearch,
  fetchNearbyServicesFromPlaces,
  isCacheEntryFresh,
  isUnderDailyPlacesSearchLimit,
  isValidNearbyServicesText,
  mapPlacesResponseToResults,
  resolveNearbyServices,
} from "../nearbyServicesCore";

function fakeResponse(status: number, jsonBody: unknown): Response {
  return {
    ok: status >= 200 && status < 300,
    status,
    json: async () => jsonBody,
  } as unknown as Response;
}

function fakeFetch(impl: (...args: unknown[]) => Promise<Response> | Response) {
  return vi.fn(impl) as unknown as typeof fetch;
}

function firstFetchCallArgs(fetchImpl: typeof fetch): [string, RequestInit] {
  return (
    fetchImpl as unknown as { mock: { calls: Array<[string, RequestInit]> } }
  ).mock.calls[0];
}

describe("isValidNearbyServicesText", () => {
  it("geçerli kısa metni kabul eder", () => {
    expect(isValidNearbyServicesText("Samsung")).toBe(true);
  });

  it("boş stringi reddeder", () => {
    expect(isValidNearbyServicesText("")).toBe(false);
  });

  it("yalnız boşluktan oluşan stringi reddeder", () => {
    expect(isValidNearbyServicesText("   ")).toBe(false);
  });

  it("string olmayan değerleri reddeder", () => {
    expect(isValidNearbyServicesText(42)).toBe(false);
    expect(isValidNearbyServicesText(undefined)).toBe(false);
    expect(isValidNearbyServicesText(null)).toBe(false);
  });

  it(`${NEARBY_SERVICES_TEXT_MAX_LENGTH} karakteri aşan metni reddeder`, () => {
    const tooLong = "a".repeat(NEARBY_SERVICES_TEXT_MAX_LENGTH + 1);
    expect(isValidNearbyServicesText(tooLong)).toBe(false);
  });

  it(`tam ${NEARBY_SERVICES_TEXT_MAX_LENGTH} karakteri kabul eder`, () => {
    const maxLen = "a".repeat(NEARBY_SERVICES_TEXT_MAX_LENGTH);
    expect(isValidNearbyServicesText(maxLen)).toBe(true);
  });

  it("kontrol karakteri içeren metni reddeder", () => {
    expect(isValidNearbyServicesText("Samsung\n")).toBe(false);
    expect(isValidNearbyServicesText("Sam\x00sung")).toBe(false);
    expect(isValidNearbyServicesText("Sam\tsung")).toBe(false);
  });
});

describe("buildServiceSearchCacheKey", () => {
  it("brand_city biçiminde üretir", () => {
    expect(buildServiceSearchCacheKey("Samsung", "Ankara")).toBe("samsung_ankara");
  });

  it("baştaki/sondaki boşlukları ve büyük/küçük harfi normalize eder", () => {
    expect(buildServiceSearchCacheKey("  Samsung ", " ANKARA  ")).toBe(
      "samsung_ankara"
    );
  });

  it("'/' karakterini '-' ile değiştirir (Firestore doküman ID kısıtı)", () => {
    expect(buildServiceSearchCacheKey("A/C", "Izmir")).toBe("a-c_izmir");
  });
});

describe("isCacheEntryFresh", () => {
  const now = Date.parse("2026-08-17T12:00:00.000Z");

  it("TTL içindeyse true döner", () => {
    const cachedAt = now - 1 * 24 * 60 * 60 * 1000; // 1 gün önce
    expect(isCacheEntryFresh(cachedAt, now)).toBe(true);
  });

  it(`tam ${NEARBY_SERVICES_CACHE_TTL_DAYS} gün önce ise (TTL sınırında) false döner`, () => {
    const cachedAt = now - NEARBY_SERVICES_CACHE_TTL_DAYS * 24 * 60 * 60 * 1000;
    expect(isCacheEntryFresh(cachedAt, now)).toBe(false);
  });

  it("TTL'den eskiyse false döner", () => {
    const cachedAt = now - 31 * 24 * 60 * 60 * 1000;
    expect(isCacheEntryFresh(cachedAt, now)).toBe(false);
  });

  it("özel ttlDays parametresini kullanır", () => {
    const cachedAt = now - 2 * 24 * 60 * 60 * 1000;
    expect(isCacheEntryFresh(cachedAt, now, 1)).toBe(false);
    expect(isCacheEntryFresh(cachedAt, now, 3)).toBe(true);
  });
});

describe("isUnderDailyPlacesSearchLimit", () => {
  it(`limitin altındaysa (${DAILY_PLACES_SEARCH_LIMIT - 1}) true döner`, () => {
    expect(isUnderDailyPlacesSearchLimit(DAILY_PLACES_SEARCH_LIMIT - 1)).toBe(true);
  });

  it(`tam limitteyse (${DAILY_PLACES_SEARCH_LIMIT}) false döner`, () => {
    expect(isUnderDailyPlacesSearchLimit(DAILY_PLACES_SEARCH_LIMIT)).toBe(false);
  });

  it("özel limit parametresini kullanır", () => {
    expect(isUnderDailyPlacesSearchLimit(4, 5)).toBe(true);
    expect(isUnderDailyPlacesSearchLimit(5, 5)).toBe(false);
  });
});

describe("buildPlacesSearchQuery", () => {
  it("'<brand> yetkili servis <city>' biçiminde üretir", () => {
    expect(buildPlacesSearchQuery({ brand: "Samsung", city: "Ankara" })).toBe(
      "Samsung yetkili servis Ankara"
    );
  });

  it("brand/city'deki baştaki/sondaki boşlukları kırpar", () => {
    expect(
      buildPlacesSearchQuery({ brand: " Samsung ", city: " Ankara " })
    ).toBe("Samsung yetkili servis Ankara");
  });
});

describe("PLACES_ATTRIBUTION", () => {
  it("lisans şartı metniyle birebir eşleşir", () => {
    expect(PLACES_ATTRIBUTION).toBe("Powered by Google");
  });
});

describe("callPlacesTextSearch", () => {
  it("doğru URL/başlık/gövdeyle POST atar", async () => {
    const fetchImpl = fakeFetch(async () => fakeResponse(200, { places: [] }));

    await callPlacesTextSearch(fetchImpl, "Samsung yetkili servis Ankara", "test-key");

    expect(fetchImpl).toHaveBeenCalledTimes(1);
    const [url, init] = firstFetchCallArgs(fetchImpl);
    expect(url).toBe("https://places.googleapis.com/v1/places:searchText");
    expect(init.method).toBe("POST");

    const headers = init.headers as Record<string, string>;
    expect(headers["X-Goog-Api-Key"]).toBe("test-key");
    expect(headers["X-Goog-FieldMask"]).toContain("places.displayName");
    expect(headers["X-Goog-FieldMask"]).toContain("places.formattedAddress");
    expect(headers["X-Goog-FieldMask"]).toContain("places.nationalPhoneNumber");
    expect(headers["X-Goog-FieldMask"]).toContain("places.googleMapsUri");

    const body = JSON.parse(init.body as string);
    expect(body).toEqual({
      textQuery: "Samsung yetkili servis Ankara",
      regionCode: "TR",
      languageCode: "tr",
    });
  });

  it("401 -> auth kind (yapılandırma hatası)", async () => {
    const fetchImpl = fakeFetch(async () =>
      fakeResponse(401, {
        error: { code: 401, status: "UNAUTHENTICATED", message: "bad key" },
      })
    );
    await expect(
      callPlacesTextSearch(fetchImpl, "q", "bad-key")
    ).rejects.toMatchObject({ kind: "auth" });
  });

  it("429 -> quota kind (resource-exhausted)", async () => {
    const fetchImpl = fakeFetch(async () =>
      fakeResponse(429, {
        error: { code: 429, status: "RESOURCE_EXHAUSTED", message: "quota" },
      })
    );
    await expect(
      callPlacesTextSearch(fetchImpl, "q", "key")
    ).rejects.toMatchObject({ kind: "quota" });
  });

  it("RESOURCE_EXHAUSTED gövdeli 403 de quota kind sayılır", async () => {
    const fetchImpl = fakeFetch(async () =>
      fakeResponse(403, {
        error: { code: 403, status: "RESOURCE_EXHAUSTED", message: "quota" },
      })
    );
    await expect(
      callPlacesTextSearch(fetchImpl, "q", "key")
    ).rejects.toMatchObject({ kind: "quota" });
  });

  it("diğer hatalar (ör. 500) -> api kind (internal)", async () => {
    const fetchImpl = fakeFetch(async () => fakeResponse(500, { error: { code: 500 } }));
    await expect(
      callPlacesTextSearch(fetchImpl, "q", "key")
    ).rejects.toMatchObject({ kind: "api" });
  });

  it("ağ hatası (fetch reddi) -> unknown kind", async () => {
    const fetchImpl = fakeFetch(async () => {
      throw new Error("network down");
    });
    await expect(
      callPlacesTextSearch(fetchImpl, "q", "key")
    ).rejects.toMatchObject({ kind: "unknown" });
  });

  it("hatalar NearbyServicesCoreError örneğidir", async () => {
    const fetchImpl = fakeFetch(async () => fakeResponse(500, {}));
    await expect(
      callPlacesTextSearch(fetchImpl, "q", "key")
    ).rejects.toBeInstanceOf(NearbyServicesCoreError);
  });
});

describe("mapPlacesResponseToResults", () => {
  it("name/address/phone/mapsUrl alanlarını doğru dönüştürür", () => {
    const results = mapPlacesResponseToResults({
      places: [
        {
          displayName: { text: "ABC Teknik Servis" },
          formattedAddress: "Örnek Mah. No:1, Ankara",
          nationalPhoneNumber: "0312 555 00 00",
          googleMapsUri: "https://maps.google.com/?cid=123",
        },
      ],
    });
    expect(results).toEqual([
      {
        name: "ABC Teknik Servis",
        address: "Örnek Mah. No:1, Ankara",
        phone: "0312 555 00 00",
        mapsUrl: "https://maps.google.com/?cid=123",
      },
    ]);
  });

  it("telefon alanı yoksa null döner", () => {
    const results = mapPlacesResponseToResults({
      places: [
        {
          displayName: { text: "XYZ Servis" },
          formattedAddress: "Adres",
          googleMapsUri: "https://maps.google.com/?cid=456",
        },
      ],
    });
    expect(results[0].phone).toBeNull();
  });

  it("displayName olmayan sonucu atlar", () => {
    const results = mapPlacesResponseToResults({
      places: [
        { formattedAddress: "İsimsiz sonuç adresi" },
        { displayName: { text: "Geçerli Servis" } },
      ],
    });
    expect(results).toHaveLength(1);
    expect(results[0].name).toBe("Geçerli Servis");
  });

  it("places alanı yoksa boş dizi döner", () => {
    expect(mapPlacesResponseToResults({})).toEqual([]);
  });
});

describe("fetchNearbyServicesFromPlaces", () => {
  it("sorgu kurar, Places'i çağırır ve sonucu dönüştürür", async () => {
    const fetchImpl = fakeFetch(async () =>
      fakeResponse(200, {
        places: [{ displayName: { text: "Servis" }, formattedAddress: "Adres" }],
      })
    );
    const results = await fetchNearbyServicesFromPlaces(
      fetchImpl,
      { brand: "Samsung", city: "Ankara" },
      "key"
    );
    expect(results).toEqual([
      { name: "Servis", address: "Adres", phone: null, mapsUrl: "" },
    ]);
  });
});

function makeDeps(overrides: Partial<NearbyServicesDeps> = {}): NearbyServicesDeps {
  return {
    fetchImpl: fakeFetch(async () =>
      fakeResponse(200, {
        places: [{ displayName: { text: "Servis" }, formattedAddress: "Adres" }],
      })
    ),
    apiKey: "key",
    readCache: vi.fn(async () => null),
    writeCache: vi.fn(async () => {}),
    consumeQuota: vi.fn(async () => {}),
    ...overrides,
  };
}

describe("resolveNearbyServices — önbellek/kota/Places orkestrasyonu", () => {
  it("önbellek TAZEYSE Places'e hiç gitmez, kota tüketmez, önbelleğe yazmaz", async () => {
    const cachedResults: NearbyServiceResult[] = [
      { name: "Önbellek Servis", address: "A", phone: null, mapsUrl: "" },
    ];
    const nowMs = Date.parse("2026-08-17T12:00:00.000Z");
    const deps = makeDeps({
      readCache: vi.fn(async () => ({
        results: cachedResults,
        cachedAtMs: nowMs - 1000,
      })),
      nowMs,
    });

    const response = await resolveNearbyServices(
      { brand: "Samsung", city: "Ankara" },
      deps
    );

    expect(response).toEqual({ results: cachedResults, attribution: PLACES_ATTRIBUTION });
    expect(deps.fetchImpl).not.toHaveBeenCalled();
    expect(deps.consumeQuota).not.toHaveBeenCalled();
    expect(deps.writeCache).not.toHaveBeenCalled();
  });

  it("önbellek YOKSA kota tüketir, Places'i çağırır ve sonucu önbelleğe yazar", async () => {
    const nowMs = Date.parse("2026-08-17T12:00:00.000Z");
    const deps = makeDeps({ nowMs });

    const response = await resolveNearbyServices(
      { brand: "Samsung", city: "Ankara" },
      deps
    );

    expect(response).toEqual({
      results: [{ name: "Servis", address: "Adres", phone: null, mapsUrl: "" }],
      attribution: PLACES_ATTRIBUTION,
    });
    expect(deps.consumeQuota).toHaveBeenCalledTimes(1);
    expect(deps.fetchImpl).toHaveBeenCalledTimes(1);
    expect(deps.writeCache).toHaveBeenCalledTimes(1);
    expect(deps.writeCache).toHaveBeenCalledWith("samsung_ankara", {
      results: response.results,
      cachedAtMs: nowMs,
    });
  });

  it("önbellek SÜRESİ GEÇMİŞSE (TTL aşılmış) tekrar Places'e gider", async () => {
    const nowMs = Date.parse("2026-08-17T12:00:00.000Z");
    const staleCachedAt =
      nowMs - (NEARBY_SERVICES_CACHE_TTL_DAYS + 1) * 24 * 60 * 60 * 1000;
    const deps = makeDeps({
      readCache: vi.fn(async () => ({
        results: [{ name: "Eski", address: "", phone: null, mapsUrl: "" }],
        cachedAtMs: staleCachedAt,
      })),
      nowMs,
    });

    const response = await resolveNearbyServices(
      { brand: "Samsung", city: "Ankara" },
      deps
    );

    expect(deps.consumeQuota).toHaveBeenCalledTimes(1);
    expect(deps.fetchImpl).toHaveBeenCalledTimes(1);
    expect(response.results).toEqual([
      { name: "Servis", address: "Adres", phone: null, mapsUrl: "" },
    ]);
  });

  it("kota tükenmişse (consumeQuota reddeder) Places'e HİÇ gitmez", async () => {
    const quotaError = new Error("kota aşıldı");
    const deps = makeDeps({
      consumeQuota: vi.fn(async () => {
        throw quotaError;
      }),
    });

    await expect(
      resolveNearbyServices({ brand: "Samsung", city: "Ankara" }, deps)
    ).rejects.toBe(quotaError);
    expect(deps.fetchImpl).not.toHaveBeenCalled();
    expect(deps.writeCache).not.toHaveBeenCalled();
  });
});
