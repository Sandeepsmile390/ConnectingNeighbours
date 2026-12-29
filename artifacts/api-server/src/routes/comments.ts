import { Router } from "express";
import { db, commentsTable, postsTable, eq, desc, sql } from "@workspace/db";
import { CreateCommentBody } from "@workspace/api-zod";
import { getOrCreateNeighborhoodUser } from "./users.js";
import { parsePositiveInt, sendBadId } from "../lib/http.js";

const router = Router();

function formatComment(comment: any, author: any) {
  return {
    id: comment.id,
    postId: comment.postId,
    authorId: comment.authorId,
    author: {
      id: author.id,
      replitId: author.replitId,
      name: author.name,
      username: author.username,
      bio: author.bio,
      apartment: author.apartment,
      avatarUrl: author.avatarUrl,
      phone: author.phone,
      isVerified: author.isVerified,
      joinedAt: author.joinedAt,
    },
    content: comment.content,
    createdAt: comment.createdAt,
  };
}

// GET /posts/:postId/comments
router.get("/posts/:postId/comments", async (req, res) => {
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }
  const postId = parsePositiveInt(req.params.postId);
  if (!postId) { sendBadId(res, "post ID"); return; }

  const post = await db.query.postsTable.findFirst({
    where: eq(postsTable.id, postId),
    with: { author: true },
  });
  if (!post) { res.status(404).json({ error: "Post not found" }); return; }
  if ((post as any).author.colonyId !== nbUser.colonyId) {
    res.status(403).json({ error: "Forbidden: Post belongs to another colony" });
    return;
  }

  const comments = await db.query.commentsTable.findMany({
    where: eq(commentsTable.postId, postId),
    orderBy: [desc(commentsTable.createdAt)],
    with: { author: true },
  });

  const result = comments.map(c => formatComment(c, (c as any).author));
  res.json(result);
});

// POST /posts/:postId/comments
router.post("/posts/:postId/comments", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const postId = parsePositiveInt(req.params.postId);
  if (!postId) { sendBadId(res, "post ID"); return; }
  const body = CreateCommentBody.parse(req.body);

  const post = await db.query.postsTable.findFirst({
    where: eq(postsTable.id, postId),
    with: { author: true },
  });
  if (!post) { res.status(404).json({ error: "Post not found" }); return; }
  if ((post as any).author.colonyId !== nbUser.colonyId) {
    res.status(403).json({ error: "Forbidden: Post belongs to another colony" });
    return;
  }

  const comment = await db.transaction(async (tx) => {
    const [inserted] = await tx.insert(commentsTable).values({
      postId,
      authorId: nbUser.id,
      content: body.content,
    }).returning();
    await tx.update(postsTable)
      .set({ commentsCount: sql`${postsTable.commentsCount} + 1` })
      .where(eq(postsTable.id, postId));
    return inserted;
  });

  res.status(201).json(formatComment(comment, nbUser));
});

// DELETE /comments/:id
router.delete("/comments/:id", async (req, res) => {
  if (!req.isAuthenticated()) { res.status(401).json({ error: "Unauthorized" }); return; }
  const nbUser = await getOrCreateNeighborhoodUser(req);
  if (!nbUser) { res.status(401).json({ error: "Unauthorized" }); return; }

  const id = parsePositiveInt(req.params.id);
  if (!id) { sendBadId(res, "comment ID"); return; }
  const comment = await db.query.commentsTable.findFirst({
    where: eq(commentsTable.id, id),
  });
  if (!comment) { res.status(404).json({ error: "Comment not found" }); return; }

  // Only the author can delete the comment
  if (comment.authorId !== nbUser.id) {
    res.status(403).json({ error: "Forbidden" });
    return;
  }

  await db.transaction(async (tx) => {
    await tx.delete(commentsTable).where(eq(commentsTable.id, id));
    await tx.update(postsTable)
      .set({ commentsCount: sql`GREATEST(0, ${postsTable.commentsCount} - 1)` })
      .where(eq(postsTable.id, comment.postId));
  });

  res.status(204).send();
});

export default router;
