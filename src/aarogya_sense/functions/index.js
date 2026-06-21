/* index.js
   Firebase Cloud Function: composeAIReport
   - Demo-friendly: returns a safe fallback when the LLM call fails.
   - Uses functions.config().groq.key (or process.env.GROQ_API_KEY).
   - Writes an audit doc to users/{uid}/insights.
*/

const functions = require("firebase-functions");
const admin = require("firebase-admin");
const fetch = require("node-fetch"); // node-fetch v2 style

admin.initializeApp();

// Config / constants
const GROQ_URL =
  process.env.GROQ_URL ||
  functions.config()?.groq?.url ||
  "https://api.groq.com/openai/v1/chat/completions";
const GROQ_KEY = process.env.GROQ_API_KEY || functions.config()?.groq?.key;
const RATE_LIMIT_WINDOW_SECONDS = 60;
const MAX_CALLS_PER_WINDOW = 6;
const DEMO_MODE = process.env.DEMO_MODE === "1" || false; // flip to '1' if you want forced demo mode

// Basic per-user rate limiter (firestore doc)
async function checkAndIncrementRateLimit(uid) {
  const ref = admin.firestore().collection("_ai_rate_limit").doc(uid);
  return admin.firestore().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const now = admin.firestore.Timestamp.now();
    if (!snap.exists) {
      tx.set(ref, { count: 1, windowStart: now });
      return { allowed: true, remaining: MAX_CALLS_PER_WINDOW - 1 };
    }
    const data = snap.data() || {};
    const windowStart = data.windowStart || now;
    const count = data.count || 0;
    const elapsed = now.seconds - windowStart.seconds;
    if (elapsed >= RATE_LIMIT_WINDOW_SECONDS) {
      tx.set(ref, { count: 1, windowStart: now });
      return { allowed: true, remaining: MAX_CALLS_PER_WINDOW - 1 };
    } else {
      if (count >= MAX_CALLS_PER_WINDOW) {
        return {
          allowed: false,
          retryAfter: RATE_LIMIT_WINDOW_SECONDS - elapsed,
        };
      } else {
        tx.update(ref, { count: admin.firestore.FieldValue.increment(1) });
        return { allowed: true, remaining: MAX_CALLS_PER_WINDOW - (count + 1) };
      }
    }
  });
}

function tryParseModelText(text) {
  if (!text || typeof text !== "string") return null;
  try {
    return JSON.parse(text);
  } catch (e) {
    const match = text.match(/\{[\s\S]*\}/);
    if (match) {
      try {
        return JSON.parse(match[0]);
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}

function validateLLMOutput(obj) {
  if (!obj || typeof obj !== "object") return false;
  const severity = obj.severity;
  const summary = obj.summary;
  const actions = obj.actions;
  const confidence = Number(obj.confidence ?? 0);
  const allowedSev = ["low", "moderate", "high", "urgent", "unknown"];
  if (!severity || !allowedSev.includes(String(severity))) return false;
  if (!summary || typeof summary !== "string" || summary.trim().length < 3)
    return false;
  if (!Array.isArray(actions)) return false;
  if (actions.some((a) => typeof a !== "string")) return false;
  if (Number.isNaN(confidence) || confidence < 0 || confidence > 1)
    return false;
  return true;
}

exports.composeAIReport = functions.https.onCall(async (data, context) => {
  // require auth
  if (!context.auth)
    throw new functions.https.HttpsError(
      "unauthenticated",
      "Authentication required.",
    );
  const uid = context.auth.uid;

  functions.logger.debug({ message: "composeAIReport called", uid });

  // quick rate-limit
  try {
    const rl = await checkAndIncrementRateLimit(uid);
    if (!rl.allowed) {
      throw new functions.https.HttpsError(
        "resource-exhausted",
        `Rate limit exceeded. Try again in ${Math.ceil(rl.retryAfter)}s`,
      );
    }
  } catch (err) {
    functions.logger.warn("Rate-limit check error", err);
    // continue, not fatal (best-effort)
  }

  // consent check: if user wants to send voiceNote, ensure consent
  try {
    const profileSnap = await admin
      .firestore()
      .collection("users")
      .doc(uid)
      .get();
    const consent =
      (profileSnap.exists ? profileSnap.data()?.consent : null) || {};
    const voiceNote = data?.voiceNote ?? "";
    if (voiceNote && !consent.voice_to_cloud) {
      throw new functions.https.HttpsError(
        "permission-denied",
        "User has not consented to upload voice notes to cloud LLM.",
      );
    }
  } catch (err) {
    if (err instanceof functions.https.HttpsError) throw err;
    functions.logger.warn("Consent check error:", err?.message || err);
  }

  // input
  const vitals = Array.isArray(data?.vitals) ? data.vitals : [];
  // build a simple system/user prompt for the LLM
  const system = `You are ArogyaSense Assistant. Return JSON only with keys: severity (one of low,moderate,high,urgent,unknown), summary (short string), actions (array of short strings), confidence (0.0-1.0). No extra commentary.`;
  const userPrompt = `Vitals: ${JSON.stringify(vitals)}\nReturn valid JSON only.`;

  // If DEMO_MODE set, return a canned result immediately
  if (DEMO_MODE) {
    const demo = {
      severity: "moderate",
      summary: "Avg HR slightly elevated • Min SpO₂ 95% • Activity adequate",
      actions: [
        "Rest and monitor symptoms.",
        "Increase light activity later today.",
        "Keep monitoring SpO₂ and seek care if symptoms worsen.",
      ],
      confidence: 0.85,
    };
    // write audit
    await admin
      .firestore()
      .collection("users")
      .doc(uid)
      .collection("insights")
      .add({
        userId: uid,
        source: "llm-demo",
        summary: demo.summary,
        severity: demo.severity,
        actions: demo.actions,
        confidence: demo.confidence,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        meta: { demo: true },
      });
    return demo;
  }

  // attempt LLM call
  try {
    if (!GROQ_KEY) {
      functions.logger.warn("AI API key not configured on server.");
      throw new functions.https.HttpsError(
        "failed-precondition",
        "AI API key not configured on server.",
      );
    }

    // Body: adapt to your LLM provider shape. This is a generic "chat" format.
    const body = {
      model: "gpt-oss-8b", // <-- if you hit model_not_found, change this to a supported model for your account
      messages: [
        { role: "system", content: system },
        { role: "user", content: userPrompt },
      ],
      temperature: 0.0,
      max_tokens: 400,
    };

    const resp = await fetch(GROQ_URL, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${GROQ_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(body),
      // node-fetch v2 (no timeout option here); the SDK-level timeout is controlled in the client callable options
    });

    if (!resp.ok) {
      const txt = await resp.text();
      functions.logger.warn("LLM non-OK reply", resp.status, txt);
      // fallback demo when external LLM fails (keeps demo stable for hackathon)
      const demo = {
        severity: "moderate",
        summary: "Avg HR slightly elevated • Min SpO₂ 95% • Activity adequate",
        actions: [
          "Rest and monitor symptoms.",
          "Increase light activity later today.",
          "Keep monitoring SpO₂ and seek care if symptoms worsen.",
        ],
        confidence: 0.85,
      };
      await admin
        .firestore()
        .collection("users")
        .doc(uid)
        .collection("insights")
        .add({
          userId: uid,
          source: "llm-fallback",
          summary: demo.summary,
          severity: demo.severity,
          actions: demo.actions,
          confidence: demo.confidence,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          meta: { modelError: (txt || "").slice(0, 1000), status: resp.status },
        });
      return demo;
    }

    const json = await resp.json();
    // general extraction for chat APIs: content may live under choices[0].message.content or choices[0].text
    const text =
      json?.choices?.[0]?.message?.content ?? json?.choices?.[0]?.text ?? "";
    const parsed = tryParseModelText(text);

    if (!parsed || !validateLLMOutput(parsed)) {
      functions.logger.warn("LLM validation failed. Parsed:", parsed);
      const demo = {
        severity: "moderate",
        summary: "Avg HR slightly elevated • Min SpO₂ 95% • Activity adequate",
        actions: [
          "Rest and monitor symptoms.",
          "Increase light activity later today.",
          "Keep monitoring SpO₂ and seek care if symptoms worsen.",
        ],
        confidence: 0.75,
      };
      await admin
        .firestore()
        .collection("users")
        .doc(uid)
        .collection("insights")
        .add({
          userId: uid,
          source: "llm-invalid",
          summary: demo.summary,
          severity: demo.severity,
          actions: demo.actions,
          confidence: demo.confidence,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          meta: { parseOk: !!parsed },
        });
      return demo;
    }

    const sanitized = {
      severity: String(parsed.severity),
      summary: String(parsed.summary).trim(),
      actions: Array.isArray(parsed.actions)
        ? parsed.actions.map(String).slice(0, 8)
        : [],
      confidence: Math.max(0, Math.min(1, Number(parsed.confidence) || 0)),
    };

    // persist audit doc
    try {
      await admin
        .firestore()
        .collection("users")
        .doc(uid)
        .collection("insights")
        .add({
          userId: uid,
          source: "llm",
          summary: sanitized.summary,
          severity: sanitized.severity,
          actions: sanitized.actions,
          confidence: sanitized.confidence,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          meta: { modelResponseId: json?.id ?? null },
        });
    } catch (e) {
      functions.logger.warn("Failed to write insight audit doc:", e);
    }

    return sanitized;
  } catch (err) {
    functions.logger.error("composeAIReport error", err);
    // surface a friendly error to client (and allow client-side fallback)
    throw new functions.https.HttpsError("unavailable", "LLM service failed.");
  }
});

const messaging = admin.messaging();

exports.onCriticalHealthSample = functions.database
  .ref("/health_data/{uid}/{sampleId}")
  .onCreate(async (snapshot, context) => {
    const uid = context.params.uid;
    const data = snapshot.val();

    const spo2 = data.spo2;
    const heartRate = data.heartRate;
    const stressScore = data.stressScore;
    const fallDetected = data.fallDetected;

    // 1) Simple risk rules – tune as needed
    const isCritical =
      (spo2 !== undefined && spo2 < 92) ||
      (heartRate !== undefined && heartRate > 120) ||
      (stressScore !== undefined && stressScore > 80) ||
      fallDetected === true;

    if (!isCritical) return null;

    // 2) Load user profile from Firestore
    const userDoc = await admin.firestore().doc(`users/${uid}`).get();
    if (!userDoc.exists) return null;

    const userData = userDoc.data() || {};
    const sharedWith = userData.sharedWith || [];

    const targetUids = [uid, ...sharedWith];

    // 3) Fetch FCM tokens for user + family
    const userSnaps = await Promise.all(
      targetUids.map((tid) => admin.firestore().doc(`users/${tid}`).get()),
    );

    const tokens = userSnaps.map((d) => d.data()?.fcmToken).filter((t) => !!t);

    if (!tokens.length) return null;

    // 4) Build high‑priority notification
    const title = "Urgent health alert";
    const body = `Abnormal vitals detected for ${userData.name || "your family member"}.`;

    const message = {
      notification: { title, body },
      android: { priority: "high" }, // high priority on Android[web:196]
      apns: { headers: { "apns-priority": "10" } }, // high priority on iOS[web:193]
      data: {
        type: "critical_alert",
        uid,
        spo2: spo2?.toString() ?? "",
        heartRate: heartRate?.toString() ?? "",
        stressScore: stressScore?.toString() ?? "",
      },
      tokens,
    };

    // 5) Send to all tokens
    const response = await messaging.sendEachForMulticast(message); //[web:191]
    await admin
      .firestore()
      .collection("users")
      .doc(uid)
      .collection("alerts")
      .add({
        title: "Urgent health alert",
        message: `Abnormal vitals detected for ${userData.name || "your family member"}.`,
        type: "critical",
        spo2,
        heartRate,
        stressScore,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });

    functions.logger.info("Critical alert sent", {
      uid,
      tokens: tokens.length,
      success: response.successCount,
      failure: response.failureCount,
    });

    return null;
  });

exports.sendEmergencyAlert = functions.https.onCall(async (data, context) => {
  const patientUid = data.patientUid;
  if (!patientUid) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "patientUid is required",
    );
  }

  // 1) Get family UIDs for this patient
  const patientDoc = await admin
    .firestore()
    .collection("users")
    .doc(patientUid)
    .get();

  const sharedWith = patientDoc.get("sharedWith") || {};
  const familyUids = Object.keys(sharedWith);

  if (familyUids.length === 0) {
    console.log("No family linked to patient", patientUid);
    return { sent: 0 };
  }

  // 2) Collect tokens
  const tokens = [];
  for (const uid of familyUids) {
    const doc = await admin.firestore().collection("users").doc(uid).get();
    const token = doc.get("fcmToken");
    if (token) tokens.push(token);
  }

  if (tokens.length === 0) {
    console.log("No tokens for family of", patientUid);
    return { sent: 0 };
  }

  // 3) Send high-priority notification
  const message = {
    notification: {
      title: "Emergency alert",
      body: "A critical health event was detected for your family member.",
    },
    android: { priority: "high" },
    data: {
      type: "emergency",
      patientUid,
    },
    tokens,
  };

  const resp = await admin.messaging().sendEachForMulticast(message);
  console.log("Sent emergency alert:", resp.successCount);
  return { sent: resp.successCount };
});
