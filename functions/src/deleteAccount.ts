/**
 * Callable Cloud Function: çağıran kullanıcının hesabını ve TÜM kasa verisini
 * kalıcı olarak siler. Play Console "Veri güvenliği" formundaki "kullanıcı
 * uygulama içinden hesabını silebiliyor" beyanının karşılığıdır — bu
 * fonksiyon deploy edilmeden o beyan doğru değildir.
 */
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { logger } from "firebase-functions/v2";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import {
  DeleteAccountStepResult,
  allStepsOk,
  buildUserStoragePrefix,
} from "./deleteAccountCore";

const REGION = "europe-west1";

interface DeleteAccountResponse {
  ok: boolean;
  steps: DeleteAccountStepResult[];
}

/**
 * GÜVENLİK KURALI (İHLAL EDİLEMEZ): silinecek uid YALNIZCA
 * `request.auth.uid`'den okunur. Fonksiyon `request.data`'yı hiç OKUMAZ —
 * yani bir uid'i parametre olarak kabul etmenin bir yolu YOK. Aksi halde
 * kimlik doğrulamalı herhangi bir kullanıcı başka birinin uid'ini vererek
 * onun hesabını silebilirdi.
 */
export const deleteAccount = onCall(
  {
    region: REGION,
    // Diğer callable'larla (getIngestAlias) TUTARLI: App Check yaptırımı
    // Firebase konsolunda henüz AÇIK değil (bkz. main.dart'taki
    // FirebaseAppCheck.instance.activate yorumu) — istemci token üretiyor
    // ama bu yüzden hiçbir istek reddedilmiyor. `enforceAppCheck: false`
    // mevcut durumu doğru yansıtıyor; enforcement açılınca TÜM callable'larla
    // birlikte gözden geçirilmeli.
    enforceAppCheck: false,
  },
  async (request): Promise<DeleteAccountResponse> => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Bu işlev yalnızca kimlik doğrulamalı çağrılarla kullanılabilir."
      );
    }

    const uid = request.auth.uid;
    const steps: DeleteAccountStepResult[] = [];
    const db = getFirestore();

    // (a) Storage: users/{uid}/ altındaki tüm dosyalar (fatura görüntü/PDF'leri).
    try {
      const bucket = getStorage().bucket();
      const [files] = await bucket.getFiles({
        prefix: buildUserStoragePrefix(uid),
      });
      const results = await Promise.allSettled(
        files.map((file) => file.delete())
      );
      const failedCount = results.filter(
        (r) => r.status === "rejected"
      ).length;
      const deletedCount = files.length - failedCount;
      steps.push({ step: "storage", ok: failedCount === 0, count: deletedCount });
      logger.info(
        `deleteAccount: adım=storage silinen=${deletedCount}${
          failedCount > 0 ? ` basarisiz=${failedCount}` : ""
        } uid=${uid}`
      );
    } catch (error) {
      steps.push({
        step: "storage",
        ok: false,
        error: (error as Error)?.message,
      });
      logger.error("deleteAccount: storage silme hatası", {
        uid,
        message: (error as Error)?.message,
      });
    }

    // (b) Firestore: users/{uid} dokümanı + TÜM alt koleksiyonları (recursive)
    // — products, notifications, inbox, emailIngestCounters vb. (mevcut şema,
    // bkz. firestore_product_repository.dart, inbox_repository.dart,
    // productNotifications.ts, inboundEmail.ts). Bu tek çağrı aynı zamanda
    // `users/{uid}.emailIngest.token` alanını da siler — ingestAlias.ts AYRI
    // bir token->uid koleksiyonu TUTMUYOR, token doğrudan bu dokümanın
    // içinde gömülü (bkz. ingestAlias.ts yorumu) — o yüzden token'ı
    // sahipsiz bırakmamak için ayrı bir silme adımına gerek YOK, bu adım
    // onu zaten kapsıyor.
    try {
      await db.recursiveDelete(db.collection("users").doc(uid));
      steps.push({ step: "firestore", ok: true });
      logger.info(`deleteAccount: adım=firestore silinen=users/${uid} (recursive) uid=${uid}`);
    } catch (error) {
      steps.push({
        step: "firestore",
        ok: false,
        error: (error as Error)?.message,
      });
      logger.error("deleteAccount: firestore silme hatası", {
        uid,
        message: (error as Error)?.message,
      });
    }

    // (c) Kök `feedback` koleksiyonu — users/{uid} ALTINDA DEĞİL (bilinçli
    // tasarım, bkz. feedback_service.dart + firestore.rules: saha triyajını
    // kolaylaştırmak için üst seviyede tutulur), bu yüzden (b)'nin recursive
    // silmesi bunu KAPSAMAZ. `uid` alanına göre ayrıca sorgulanıp silinir.
    // Tek kullanıcının gönderdiği geri bildirim sayısı gerçekçi olarak
    // 500'ü (tek batch limiti) hiçbir zaman aşmaz — chunking gerekmiyor.
    try {
      const feedbackSnap = await db
        .collection("feedback")
        .where("uid", "==", uid)
        .get();
      if (!feedbackSnap.empty) {
        const batch = db.batch();
        feedbackSnap.docs.forEach((doc) => batch.delete(doc.ref));
        await batch.commit();
      }
      steps.push({ step: "feedback", ok: true, count: feedbackSnap.size });
      logger.info(`deleteAccount: adım=feedback silinen=${feedbackSnap.size} uid=${uid}`);
    } catch (error) {
      steps.push({
        step: "feedback",
        ok: false,
        error: (error as Error)?.message,
      });
      logger.error("deleteAccount: feedback silme hatası", {
        uid,
        message: (error as Error)?.message,
      });
    }

    // (d) Auth kaydı — EN SON ve HATA TOLERANSSIZ: yukarıdaki adımların
    // aksine hata yutulup devam EDİLMEZ. Bu adım başarısız olursa kullanıcı
    // hâlâ giriş yapabilir durumdadır — istemci "hesabın silindi" diye
    // yanlış bilgilenmesin diye HttpsError fırlatılır (Flutter tarafı bunu
    // yakalayıp tekrar deneme sunar, signOut() ÇAĞRILMAZ).
    try {
      await getAuth().deleteUser(uid);
      steps.push({ step: "auth", ok: true });
      logger.info(`deleteAccount: adım=auth silinen=${uid} TAMAM`);
    } catch (error) {
      logger.error("deleteAccount: auth silme hatası — KRİTİK", {
        uid,
        message: (error as Error)?.message,
      });
      throw new HttpsError(
        "internal",
        "Hesap silinemedi, lütfen tekrar deneyin."
      );
    }

    logger.info(`deleteAccount: TAMAM uid=${uid} sonuc=${JSON.stringify(steps)}`);
    return { ok: allStepsOk(steps), steps };
  }
);
