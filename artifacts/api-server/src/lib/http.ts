import crypto from "crypto";
import type { Response } from "express";

export function parsePositiveInt(raw: unknown): number | null {
  if (typeof raw !== "string" && typeof raw !== "number") return null;
  const num = Number(raw);
  if (!Number.isSafeInteger(num) || num <= 0) return null;
  return num;
}

export function safeEqual(a: string, b: string): boolean {
  const bufA = Buffer.from(a);
  const bufB = Buffer.from(b);
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

export function sendBadId(res: Response, label = "ID"): void {
  res.status(400).json({ error: `Invalid ${label}` });
}

export function serializeUser(u: any) {
  return {
    id: u.id,
    replitId: u.replitId,
    name: u.name,
    username: u.username,
    bio: u.bio,
    apartment: u.apartment,
    avatarUrl: u.avatarUrl,
    phone: u.phone,
    isVerified: u.isVerified,
    joinedAt: u.joinedAt,
    colonyId: u.colonyId,
    isColonyAdmin: u.isColonyAdmin,
    isColonyApproved: u.isColonyApproved,
    twitterUrl: u.twitterUrl,
    facebookUrl: u.facebookUrl,
    linkedinUrl: u.linkedinUrl,
    instagramUrl: u.instagramUrl,
    githubUrl: u.githubUrl,
  };
}

