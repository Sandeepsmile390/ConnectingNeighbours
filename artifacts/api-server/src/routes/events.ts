import { Router, type IRouter } from "express";
import { db, eventsTable, eventRsvpsTable, neighborhoodUsersTable, eq, and, desc, sql } from "@workspace/db";
import { CreateEventBody } from "@workspace/api-zod";
import { getOrCreateNeighborhoodUser } from "./users.js";
import { parsePositiveInt, sendBadId } from "../lib/http.js";

const router = Router();

function formatEvent(e: any, organizer: any, isRsvpedByMe: boolean) {
  return {
    id: e.id,
    organizerId: e.organizerId,
    organizer: {
      id: organizer.id,
      replitId: organizer.replitId,
      name: organizer.name,
      username: organizer.username,
      bio: organizer.bio,
      apartment: organizer.apartment,
      avatarUrl: organizer.avatarUrl,
      phone: organizer.phone,
      isVerified: organizer.isVerified,
      joinedAt: organizer.joinedAt,
    },
    title: e.title,
    description: e.description,
    location: e.location,
    imageUrl: e.imageUrl,
    startsAt: e.startsAt,
    endsAt: e.endsAt,
    rsvpCount: e.rsvpCount,
    isRsvpedByMe,
    createdAt: e.createdAt,
  };
}

router.get("/events", async (req, res) => {
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser || !nbUser.colonyId) {
    res.json([]);
    return;
  }
  const myId = nbUser.id;

  const events = await db.select({
    event: eventsTable,
    organizer: neighborhoodUsersTable
  })
  .from(eventsTable)
  .innerJoin(neighborhoodUsersTable, eq(eventsTable.organizerId, neighborhoodUsersTable.id))
  .where(eq(neighborhoodUsersTable.colonyId, nbUser.colonyId))
  .orderBy(desc(eventsTable.createdAt));

  const eventIds = events.map(e => e.event.id);
  const myRsvps = myId && eventIds.length > 0
    ? await db.select({ eventId: eventRsvpsTable.eventId }).from(eventRsvpsTable).where(eq(eventRsvpsTable.userId, myId))
    : [];
  const rsvpedSet = new Set(myRsvps.map(r => r.eventId));

  res.json(events.map(e => formatEvent(e.event, e.organizer, rsvpedSet.has(e.event.id))));
});

router.post("/events", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const body = CreateEventBody.parse(req.body);
  if (!nbUser.colonyId) {
    res.status(403).json({ error: "Please join a colony before creating an event" });
    return;
  }
  if (body.endsAt && body.endsAt < body.startsAt) {
    res.status(400).json({ error: "Event end time cannot be before start time" });
    return;
  }
  const [event] = await db.insert(eventsTable).values({
    organizerId: nbUser.id,
    ...body,
  }).returning();

  res.status(201).json(formatEvent(event, nbUser, false));
});

router.get("/events/:id", async (req, res) => {
  const id = parsePositiveInt(req.params.id);
  if (!id) { sendBadId(res, "event ID"); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }
  const myId = nbUser.id;

  const event = await db.query.eventsTable.findFirst({
    where: eq(eventsTable.id, id),
    with: { organizer: true },
  });

  if (!event) { res.status(404).json({ error: "Event not found" }); return; }
  if ((event as any).organizer.colonyId !== nbUser.colonyId) {
    res.status(403).json({ error: "Forbidden: Event belongs to another colony" });
    return;
  }

  const rsvped = !!(await db.query.eventRsvpsTable.findFirst({
    where: and(eq(eventRsvpsTable.eventId, id), eq(eventRsvpsTable.userId, myId)),
  }));

  res.json(formatEvent(event, (event as any).organizer, rsvped));
});

router.delete("/events/:id", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const id = parsePositiveInt(req.params.id);
  if (!id) { sendBadId(res, "event ID"); return; }

  const event = await db.query.eventsTable.findFirst({
    where: eq(eventsTable.id, id),
    with: { organizer: true },
  });
  if (!event) { res.status(404).json({ error: "Event not found" }); return; }

  const isOrganizer = event.organizerId === nbUser.id;
  const isColonyAdmin = nbUser.isColonyAdmin && nbUser.colonyId === (event as any).organizer.colonyId;
  if (!isOrganizer && !isColonyAdmin) {
    res.status(403).json({ error: "Forbidden: Only the organizer or a colony admin can delete this event" });
    return;
  }

  await db.transaction(async (tx) => {
    await tx.delete(eventRsvpsTable).where(eq(eventRsvpsTable.eventId, id));
    await tx.delete(eventsTable).where(eq(eventsTable.id, id));
  });
  res.status(204).send();
});

router.post("/events/:id/rsvp", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const id = parsePositiveInt(req.params.id);
  if (!id) { sendBadId(res, "event ID"); return; }

  const eventWithOrg = await db.query.eventsTable.findFirst({
    where: eq(eventsTable.id, id),
    with: { organizer: true },
  });
  if (!eventWithOrg) { res.status(404).json({ error: "Event not found" }); return; }
  if ((eventWithOrg as any).organizer.colonyId !== nbUser.colonyId) {
    res.status(403).json({ error: "Forbidden: Event belongs to another colony" });
    return;
  }

  const result = await db.transaction(async (tx) => {
    const existing = await tx.query.eventRsvpsTable.findFirst({
      where: and(eq(eventRsvpsTable.eventId, id), eq(eventRsvpsTable.userId, nbUser.id)),
    });

    if (existing) {
      await tx.delete(eventRsvpsTable).where(eq(eventRsvpsTable.id, existing.id));
      const [event] = await tx
        .update(eventsTable)
        .set({ rsvpCount: sql`GREATEST(0, ${eventsTable.rsvpCount} - 1)` })
        .where(eq(eventsTable.id, id))
        .returning();
      return { rsvped: false, rsvpCount: event.rsvpCount };
    }
    await tx.insert(eventRsvpsTable).values({ eventId: id, userId: nbUser.id });
    const [event] = await tx
      .update(eventsTable)
      .set({ rsvpCount: sql`${eventsTable.rsvpCount} + 1` })
      .where(eq(eventsTable.id, id))
      .returning();
    return { rsvped: true, rsvpCount: event.rsvpCount };
  });

  res.json(result);
});

export default router;
