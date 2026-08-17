import { describe, expect, it, vi } from "vitest";

import {
  DAILY_PLACES_SEARCH_LIMIT,
  NEARBY_SERVICES_CACHE_TTL_DAYS,
  NEARBY_SERVICES_TEXT_MAX_LENGTH,
  NearbyServiceResult,
  NearbyServicesCoreError,
  NearbyServicesDeps,
  NearbyServicesLocation,
  PLACES_ATTRIBUTION,
  buildPlacesSearchQuery,
  buildServiceSearchCacheKey,
  callPlacesTextSearch,
  fetchNearbyServicesFromPlaces,
  haversineDistanceMeters,
  isCacheEntryFresh,
  isUnderDailyPlacesSearchLimit,
  isValidNearbyServicesText,
  mapPlacesResponseToResults,
  normalizeNearbyServicesLocation,
  resolveNearbyServices,
  sortResultsByDistance,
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

  it("konum verilmediyse eski (konumsuz) anahtarla AYNI sonucu üretir", () => {
    expect(buildServiceSearchCacheKey("Samsung", "Ankara")).toBe(
      buildServiceSearchCacheKey("Samsung", "Ankara", null)
    );
  });

  it("farklı konumlar FARKLI anahtar üretir", () => {
    const keyA = buildServiceSearchCacheKey("Samsung", "Ankara", {
      lat: 40.99,
      lng: 29.02,
    });
    const keyB = buildServiceSearchCacheKey("Samsung", "Ankara", {
      lat: 41.04,
      lng: 29.0,
    });
    expect(keyA).not.toBe(keyB);
  });

  it("aynı ızgara hücresindeki (2 ondalığa yuvarlanan) konumlar AYNI anahtarı paylaşır", () => {
    const keyA = buildServiceSearchCacheKey("Samsung", "Ankara", {
      lat: 40.9927,
      lng: 29.0275,
    });
    const keyB = buildServiceSearchCacheKey("Samsung", "Ankara", {
      lat: 40.9931,
      lng: 29.0279,
    });
    expect(keyA).toBe(keyB);
  });

  it("konumlu anahtar, konumsuz anahtarın ÜZERİNE ek olarak eklenir (öneki korunur)", () => {
    const withoutLocation = buildServiceSearchCacheKey("Samsung", "Ankara");
    const withLocation = buildServiceSearchCacheKey("Samsung", "Ankara", {
      lat: 40.99,
      lng: 29.02,
    });
    expect(withLocation.startsWith(`${withoutLocation}_g`)).toBe(true);
    expect(withLocation).not.toBe(withoutLocation);
  });
});

describe("normalizeNearbyServicesLocation", () => {
  it("geçerli lat/lng'i olduğu gibi döner", () => {
    expect(normalizeNearbyServicesLocation(40.9927, 29.0275)).toEqual({
      lat: 40.9927,
      lng: 29.0275,
    });
  });

  it("sınır değerleri (±90/±180) kabul eder", () => {
    expect(normalizeNearbyServicesLocation(90, 180)).toEqual({ lat: 90, lng: 180 });
    expect(normalizeNearbyServicesLocation(-90, -180)).toEqual({ lat: -90, lng: -180 });
  });

  it("aralık dışı lat/lng'i reddeder (null)", () => {
    expect(normalizeNearbyServicesLocation(999, 29)).toBeNull();
    expect(normalizeNearbyServicesLocation(40, -181)).toBeNull();
  });

  it("NaN/Infinity'i reddeder (null)", () => {
    expect(normalizeNearbyServicesLocation(NaN, 29)).toBeNull();
    expect(normalizeNearbyServicesLocation(40, Infinity)).toBeNull();
  });

  it("string/undefined/null gibi sayı olmayan değerleri reddeder", () => {
    expect(normalizeNearbyServicesLocation("40.99", 29)).toBeNull();
    expect(normalizeNearbyServicesLocation(undefined, 29)).toBeNull();
    expect(normalizeNearbyServicesLocation(40, null)).toBeNull();
    expect(normalizeNearbyServicesLocation(undefined, undefined)).toBeNull();
  });
});

describe("haversineDistanceMeters", () => {
  // Kadıköy ve Beşiktaş arası kuş uçuşu ~5-7 km.
  const kadikoy: NearbyServicesLocation = { lat: 40.9927, lng: 29.0275 };
  const besiktas: NearbyServicesLocation = { lat: 41.0422, lng: 29.0061 };

  it("bilinen iki nokta (Kadıköy-Beşiktaş) arası mesafeyi ~5-7 km aralığında hesaplar", () => {
    const meters = haversineDistanceMeters(
      kadikoy.lat,
      kadikoy.lng,
      besiktas.lat,
      besiktas.lng
    );
    expect(meters).toBeGreaterThan(5000);
    expect(meters).toBeLessThan(7000);
  });

  it("aynı nokta için 0 döner", () => {
    expect(haversineDistanceMeters(kadikoy.lat, kadikoy.lng, kadikoy.lat, kadikoy.lng)).toBe(0);
  });

  it("simetriktir (A->B == B->A)", () => {
    const ab = haversineDistanceMeters(kadikoy.lat, kadikoy.lng, besiktas.lat, besiktas.lng);
    const ba = haversineDistanceMeters(besiktas.lat, besiktas.lng, kadikoy.lat, kadikoy.lng);
    expect(ab).toBeCloseTo(ba, 6);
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
    expect(headers["X-Goog-FieldMask"]).toContain("places.location");

    const body = JSON.parse(init.body as string);
    expect(body).toEqual({
      textQuery: "Samsung yetkili servis Ankara",
      regionCode: "TR",
      languageCode: "tr",
    });
  });

  it("konum VERİLMEDİYSE gövdede locationBias yer almaz", async () => {
    const fetchImpl = fakeFetch(async () => fakeResponse(200, { places: [] }));
    await callPlacesTextSearch(fetchImpl, "q", "key");
    const [, init] = firstFetchCallArgs(fetchImpl);
    const body = JSON.parse(init.body as string);
    expect(body.locationBias).toBeUndefined();
  });

  it("konum VERİLDİYSE gövdeye locationBias dairesi eklenir", async () => {
    const fetchImpl = fakeFetch(async () => fakeResponse(200, { places: [] }));
    await callPlacesTextSearch(fetchImpl, "q", "key", { lat: 40.99, lng: 29.02 });
    const [, init] = firstFetchCallArgs(fetchImpl);
    const body = JSON.parse(init.body as string);
    expect(body.locationBias).toEqual({
      circle: {
        center: { latitude: 40.99, longitude: 29.02 },
        radius: 30000,
      },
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
  it("name/address/phone/mapsUrl/lat/lng alanlarını doğru dönüştürür", () => {
    const results = mapPlacesResponseToResults({
      places: [
        {
          displayName: { text: "ABC Teknik Servis" },
          formattedAddress: "Örnek Mah. No:1, Ankara",
          nationalPhoneNumber: "0312 555 00 00",
          googleMapsUri: "https://maps.google.com/?cid=123",
          location: { latitude: 39.92, longitude: 32.85 },
        },
      ],
    });
    expect(results).toEqual([
      {
        name: "ABC Teknik Servis",
        address: "Örnek Mah. No:1, Ankara",
        phone: "0312 555 00 00",
        mapsUrl: "https://maps.google.com/?cid=123",
        lat: 39.92,
        lng: 32.85,
        distanceMeters: null,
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

  it("location alanı yoksa lat/lng null döner", () => {
    const results = mapPlacesResponseToResults({
      places: [{ displayName: { text: "XYZ Servis" } }],
    });
    expect(results[0].lat).toBeNull();
    expect(results[0].lng).toBeNull();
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

describe("sortResultsByDistance", () => {
  const near: NearbyServiceResult = {
    name: "Yakın",
    address: "",
    phone: null,
    mapsUrl: "",
    lat: 40.9927,
    lng: 29.0275,
    distanceMeters: null,
  };
  const far: NearbyServiceResult = {
    name: "Uzak",
    address: "",
    phone: null,
    mapsUrl: "",
    lat: 41.0422,
    lng: 29.0061,
    distanceMeters: null,
  };
  const noCoords: NearbyServiceResult = {
    name: "Koordinatsız",
    address: "",
    phone: null,
    mapsUrl: "",
    lat: null,
    lng: null,
    distanceMeters: null,
  };

  it("konum verilmediyse sonuçlara DOKUNMAZ (Places sırası korunur)", () => {
    const input = [far, near];
    expect(sortResultsByDistance(input)).toBe(input);
  });

  it("konum verildiyse artan mesafeye göre sıralar ve distanceMeters doldurur", () => {
    const sorted = sortResultsByDistance([far, near, noCoords], {
      lat: 40.9927,
      lng: 29.0275,
    });
    expect(sorted.map((r) => r.name)).toEqual(["Yakın", "Uzak", "Koordinatsız"]);
    expect(sorted[0].distanceMeters).toBe(0);
    expect(sorted[1].distanceMeters).toBeGreaterThan(0);
    expect(sorted[2].distanceMeters).toBeNull();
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
      {
        name: "Servis",
        address: "Adres",
        phone: null,
        mapsUrl: "",
        lat: null,
        lng: null,
        distanceMeters: null,
      },
    ]);
  });

  it("konum verildiyse Places'e locationBias iletir ve sonuçları mesafeye göre sıralar", async () => {
    const fetchImpl = fakeFetch(async () =>
      fakeResponse(200, {
        places: [
          {
            displayName: { text: "Uzak Servis" },
            location: { latitude: 41.0422, longitude: 29.0061 },
          },
          {
            displayName: { text: "Yakın Servis" },
            location: { latitude: 40.9927, longitude: 29.0275 },
          },
        ],
      })
    );
    const results = await fetchNearbyServicesFromPlaces(
      fetchImpl,
      { brand: "Samsung", city: "İstanbul", location: { lat: 40.9927, lng: 29.0275 } },
      "key"
    );

    const [, init] = firstFetchCallArgs(fetchImpl);
    const body = JSON.parse(init.body as string);
    expect(body.locationBias).toBeDefined();

    expect(results.map((r) => r.name)).toEqual(["Yakın Servis", "Uzak Servis"]);
    expect(results[0].distanceMeters).toBe(0);
    expect(results[1].distanceMeters).toBeGreaterThan(0);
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
      {
        name: "Önbellek Servis",
        address: "A",
        phone: null,
        mapsUrl: "",
        lat: null,
        lng: null,
        distanceMeters: null,
      },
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
      results: [
        {
          name: "Servis",
          address: "Adres",
          phone: null,
          mapsUrl: "",
          lat: null,
          lng: null,
          distanceMeters: null,
        },
      ],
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
        results: [
          {
            name: "Eski",
            address: "",
            phone: null,
            mapsUrl: "",
            lat: null,
            lng: null,
            distanceMeters: null,
          },
        ],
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
      {
        name: "Servis",
        address: "Adres",
        phone: null,
        mapsUrl: "",
        lat: null,
        lng: null,
        distanceMeters: null,
      },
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

  it("konum verildiyse önbellek anahtarına ızgara eklenir (brand_city'den FARKLI)", async () => {
    const deps = makeDeps();
    const readCache = deps.readCache as ReturnType<typeof vi.fn>;

    await resolveNearbyServices(
      { brand: "Samsung", city: "Ankara", location: { lat: 40.9927, lng: 29.0275 } },
      deps
    );

    expect(readCache).toHaveBeenCalledWith("samsung_ankara_g40.99_29.03");
    expect(readCache).not.toHaveBeenCalledWith("samsung_ankara");
  });

  it("konum VERİLMEDİYSE eski (konumsuz) önbellek anahtarını kullanmaya devam eder", async () => {
    const deps = makeDeps();
    const readCache = deps.readCache as ReturnType<typeof vi.fn>;

    await resolveNearbyServices({ brand: "Samsung", city: "Ankara" }, deps);

    expect(readCache).toHaveBeenCalledWith("samsung_ankara");
  });

  it("geçersiz lat/lng (nearbyServices.ts'in normalize ettiği gibi null) yok sayılır, arama konumsuz devam eder", async () => {
    // nearbyServices.ts (callable), normalizeNearbyServicesLocation ile
    // NaN/999/string gibi geçersiz girdileri `null`'a çevirip resolveNearbyServices'e
    // location vermeden geçer — buradaki 'location: undefined' o davranışı temsil eder.
    const deps = makeDeps();
    const readCache = deps.readCache as ReturnType<typeof vi.fn>;

    const response = await resolveNearbyServices(
      { brand: "Samsung", city: "Ankara", location: undefined },
      deps
    );

    expect(readCache).toHaveBeenCalledWith("samsung_ankara");
    expect(deps.consumeQuota).toHaveBeenCalledTimes(1);
    expect(deps.fetchImpl).toHaveBeenCalledTimes(1);
    expect(response.results[0].distanceMeters).toBeNull();
  });
});
