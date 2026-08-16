import { getFirestore, Timestamp } from "firebase-admin/firestore";
import { defineString } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import {
  DEFAULT_INGEST_DOMAIN,
  buildIngestAlias,
  generateIngestToken,
} from "./ingestAliasCore";

const REGION = "europe-west1";

/**
 * E-posta ile fatura alma domaini. Sağlayıcı (Mailgun) bağlanana kadar
 * yer tutucu değerde kalır — istemci, dönen `active: false` bayrağına göre
 * "Çok yakında" rozeti gösterir.
 */
export const ingestDomain = defineString("INGEST_DOMAIN", {
  default: DEFAULT_INGEST_DOMAIN,
});

interface GetIngestAliasResponse {
  alias: string;
  /** Domain hâlâ yer tutucuysa false — istemci "Çok yakında" gösterir. */
  active: boolean;
}

interface UserEmailIngest {
  token?: string;
}

/**
 * Callable Cloud Function: çağıran kullanıcı için (yoksa) bir e-posta ingest
 * alias'ı üretir/getirir. Token `users/{uid}.emailIngest.token` alanında
 * saklanır — yalnız bu fonksiyon yazar (bkz. firestore.rules: istemci bu
 * alanı doğrudan yazamaz).
 */
export const getIngestAlias = onCall(
  { region: REGION, enforceAppCheck: false },
  async (request): Promise<GetIngestAliasResponse> => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Bu işlev yalnızca kimlik doğrulamalı çağrılarla kullanılabilir."
      );
    }

    const uid = request.auth.uid;
    const db = getFirestore();
    const userRef = db.collection("users").doc(uid);
    const snap = await userRef.get();
    const existing = snap.data()?.emailIngest as UserEmailIngest | undefined;

    const token =
      typeof existing?.token === "string" && existing.token.length > 0
        ? existing.token
        : generateIngestToken();

    if (token !== existing?.token) {
      await userRef.set(
        { emailIngest: { token, createdAt: Timestamp.now() } },
        { merge: true }
      );
    }

    const domain = ingestDomain.value();
    return {
      alias: buildIngestAlias(token, domain),
      active: domain !== DEFAULT_INGEST_DOMAIN,
    };
  }
);
