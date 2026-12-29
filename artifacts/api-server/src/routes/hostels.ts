import { Router } from "express";
import { z } from "zod";
import { db, hostelsTable, eq, desc } from "@workspace/db";
import { CreateHostelBody } from "@workspace/api-zod";
import { getOrCreateNeighborhoodUser } from "./users.js";
import { parsePositiveInt, sendBadId } from "../lib/http.js";

const UpdateHostelBody = z.object({
  name: z.string().min(1).max(255).optional(),
  address: z.string().min(1).max(255).optional(),
  description: z.string().min(1).optional(),
  contactInfo: z.string().min(1).max(255).optional(),
  price: z.number().int().nonnegative().optional(),
  isAvailable: z.boolean().optional(),
});

const router = Router();

// GET /hostels - List all hostel listings
router.get("/hostels", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser || !nbUser.colonyId) {
    res.json([]);
    return;
  }

  try {
    const hostels = await db.select()
      .from(hostelsTable)
      .where(eq(hostelsTable.colonyId, nbUser.colonyId))
      .orderBy(desc(hostelsTable.createdAt));
    res.json(hostels);
  } catch (err: any) {
    req.log.error({ err }, "Failed to fetch hostels");
    res.status(500).json({ error: "Failed to fetch hostels" });
  }
});

// POST /hostels - Add a hostel listing
router.post("/hostels", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  if (!nbUser.colonyId) {
    res.status(403).json({ error: "Please join a colony before adding a hostel listing" });
    return;
  }

  try {
    const body = CreateHostelBody.parse(req.body);
    if (!Number.isFinite(body.price) || body.price < 0) {
      res.status(400).json({ error: "Price must be a valid non-negative number" });
      return;
    }

    const [hostel] = await db.insert(hostelsTable).values({
      name: body.name,
      address: body.address,
      description: body.description,
      contactInfo: body.contactInfo,
      price: Math.round(body.price),
      colonyId: nbUser.colonyId, // Always bind to authenticated user's colony
      createdById: nbUser.id,
      isAvailable: true,
    }).returning();

    res.status(201).json(hostel);
  } catch (err: any) {
    req.log.error({ err }, "Failed to create hostel listing");
    res.status(500).json({ error: "Failed to create hostel listing" });
  }
});

// PATCH /hostels/:id - Update availability or details (owner or admin)
router.patch("/hostels/:id", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const id = parsePositiveInt(req.params.id);
  if (!id) { sendBadId(res, "hostel ID"); return; }

  const body = UpdateHostelBody.parse(req.body);
  const [hostel] = await db.select().from(hostelsTable).where(eq(hostelsTable.id, id)).limit(1);
  if (!hostel) { res.status(404).json({ error: "Hostel listing not found" }); return; }

  const isOwner = hostel.createdById === nbUser.id;
  const isColonyAdmin = nbUser.isColonyAdmin && nbUser.colonyId === hostel.colonyId;
  if (!isOwner && !isColonyAdmin) {
    res.status(403).json({ error: "Forbidden: Only the owner or a colony admin can update this listing" });
    return;
  }

  const [updated] = await db.update(hostelsTable).set(body).where(eq(hostelsTable.id, id)).returning();
  res.json(updated);
});

// DELETE /hostels/:id - Delete a hostel listing (owner or admin)
router.delete("/hostels/:id", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const id = parsePositiveInt(req.params.id);
  if (!id) { sendBadId(res, "hostel ID"); return; }

  const [hostel] = await db.select().from(hostelsTable).where(eq(hostelsTable.id, id)).limit(1);
  if (!hostel) { res.status(404).json({ error: "Hostel listing not found" }); return; }

  const isOwner = hostel.createdById === nbUser.id;
  const isColonyAdmin = nbUser.isColonyAdmin && nbUser.colonyId === hostel.colonyId;
  if (!isOwner && !isColonyAdmin) {
    res.status(403).json({ error: "Forbidden: Only the owner or a colony admin can delete this listing" });
    return;
  }

  await db.delete(hostelsTable).where(eq(hostelsTable.id, id));
  res.status(204).send();
});

export default router;
