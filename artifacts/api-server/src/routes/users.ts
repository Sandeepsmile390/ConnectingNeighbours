import { Router, type IRouter } from "express";
import { db, neighborhoodUsersTable, eq } from "@workspace/db";
import { UpdateUserBody } from "@workspace/api-zod";
import { parsePositiveInt, sendBadId } from "../lib/http.js";

const router = Router();

async function getOrCreateNeighborhoodUser(req: any) {
  if (!req.isAuthenticated()) return null;
  const user = req.user;

  let nbUser = await db.query.neighborhoodUsersTable.findFirst({
    where: eq(neighborhoodUsersTable.replitId, user.id),
  });

  if (!nbUser) {
    const [created] = await db.insert(neighborhoodUsersTable).values({
      replitId: user.id,
      name: `${user.firstName || ""} ${user.lastName || ""}`.trim() || user.username || "Neighbor",
      username: user.username || user.id,
      avatarUrl: user.profileImageUrl,
      isVerified: true,
    }).returning();
    nbUser = created;
  }

  return nbUser;
}

export { getOrCreateNeighborhoodUser };

router.get("/users", async (req, res) => {
  const currentUser = await getOrCreateNeighborhoodUser(req);
  if (!currentUser) {
    res.json([]);
    return;
  }

  let users;
  if (currentUser.colonyId) {
    users = await db.select()
      .from(neighborhoodUsersTable)
      .where(eq(neighborhoodUsersTable.colonyId, currentUser.colonyId))
      .orderBy(neighborhoodUsersTable.joinedAt);
  } else {
    users = await db.select()
      .from(neighborhoodUsersTable)
      .where(eq(neighborhoodUsersTable.id, currentUser.id))
      .orderBy(neighborhoodUsersTable.joinedAt);
  }

  const mapped = users.map(u => ({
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
  }));
  res.json(mapped);
});

router.get("/users/:id", async (req, res) => {
  const currentUser = await getOrCreateNeighborhoodUser(req);
  if (!currentUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const id = parsePositiveInt(req.params.id);
  if (!id) { sendBadId(res, "user ID"); return; }
  const user = await db.query.neighborhoodUsersTable.findFirst({
    where: eq(neighborhoodUsersTable.id, id),
  });
  if (!user) { res.status(404).json({ error: "User not found" }); return; }

  if (currentUser.id !== user.id && (currentUser.colonyId === null || currentUser.colonyId !== user.colonyId)) {
    res.status(403).json({ error: "Forbidden: You cannot view this profile" });
    return;
  }

  res.json({
    id: user.id,
    replitId: user.replitId,
    name: user.name,
    username: user.username,
    bio: user.bio,
    apartment: user.apartment,
    avatarUrl: user.avatarUrl,
    phone: user.phone,
    isVerified: user.isVerified,
    joinedAt: user.joinedAt,
    colonyId: user.colonyId,
    isColonyAdmin: user.isColonyAdmin,
    isColonyApproved: user.isColonyApproved,
    twitterUrl: user.twitterUrl,
    facebookUrl: user.facebookUrl,
    linkedinUrl: user.linkedinUrl,
    instagramUrl: user.instagramUrl,
    githubUrl: user.githubUrl,
  });
});

router.put("/users/:id", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const currentUser = await getOrCreateNeighborhoodUser(req);
  if (!currentUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const id = parsePositiveInt(req.params.id);
  if (!id) { sendBadId(res, "user ID"); return; }
  if (currentUser.id !== id) {
    res.status(403).json({ error: "Forbidden: You can only update your own profile" });
    return;
  }

  const body = UpdateUserBody.parse(req.body);

  const [updated] = await db.update(neighborhoodUsersTable)
    .set({ ...body })
    .where(eq(neighborhoodUsersTable.id, id))
    .returning();

  if (!updated) { res.status(404).json({ error: "User not found" }); return; }
  res.json({
    id: updated.id,
    replitId: updated.replitId,
    name: updated.name,
    username: updated.username,
    bio: updated.bio,
    apartment: updated.apartment,
    avatarUrl: updated.avatarUrl,
    phone: updated.phone,
    isVerified: updated.isVerified,
    joinedAt: updated.joinedAt,
    colonyId: updated.colonyId,
    isColonyAdmin: updated.isColonyAdmin,
    isColonyApproved: updated.isColonyApproved,
    twitterUrl: updated.twitterUrl,
    facebookUrl: updated.facebookUrl,
    linkedinUrl: updated.linkedinUrl,
    instagramUrl: updated.instagramUrl,
    githubUrl: updated.githubUrl,
  });
});

router.get("/auth/me", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }
  res.json({
    id: nbUser.id,
    replitId: nbUser.replitId,
    name: nbUser.name,
    username: nbUser.username,
    bio: nbUser.bio,
    apartment: nbUser.apartment,
    avatarUrl: nbUser.avatarUrl,
    phone: nbUser.phone,
    isVerified: nbUser.isVerified,
    joinedAt: nbUser.joinedAt,
    colonyId: nbUser.colonyId,
    isColonyAdmin: nbUser.isColonyAdmin,
    isColonyApproved: nbUser.isColonyApproved,
    twitterUrl: nbUser.twitterUrl,
    facebookUrl: nbUser.facebookUrl,
    linkedinUrl: nbUser.linkedinUrl,
    instagramUrl: nbUser.instagramUrl,
    githubUrl: nbUser.githubUrl,
  });
});

export default router;
