import { Router } from "express";

const router = Router();

// Endpoint for checking application updates (override via environment variables on release)
router.get("/app-version", (_req, res) => {
  const versionCodeRaw = Number(process.env.APP_VERSION_CODE ?? "101");
  res.json({
    latestVersion: process.env.APP_LATEST_VERSION ?? "1.0.1",
    minSupportedVersion: process.env.APP_MIN_SUPPORTED_VERSION ?? "1.0.0",
    androidVersionCode: Number.isSafeInteger(versionCodeRaw) ? versionCodeRaw : 101,
    apkUrl:
      process.env.APP_APK_URL ??
      "https://drive.google.com/file/d/173AOmn1l7zOF3WDDocBmKDAPu9kAgzkQ/view?usp=drivesdk",
    releaseNotes:
      process.env.APP_RELEASE_NOTES ??
      "New global notifications bell, dynamic sound chimes, and verified residency badges.",
  });
});

export default router;
