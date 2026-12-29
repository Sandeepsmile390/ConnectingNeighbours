import path from "path";
import express, { type Express, type NextFunction, type Request, type Response } from "express";
import cors from "cors";
import cookieParser from "cookie-parser";
import pinoHttp from "pino-http";
import helmet from "helmet";
import compression from "compression";
import rateLimit from "express-rate-limit";
import { ZodError } from "zod";
import router from "./routes/index.js";
import { logger } from "./lib/logger.js";
import { authMiddleware } from "./middlewares/authMiddleware.js";

const app = express();
app.set("trust proxy", 1);

// Set up security headers
app.use(
  helmet({
    contentSecurityPolicy: {
      directives: {
        defaultSrc: ["'self'"],
        scriptSrc: ["'self'", "'unsafe-inline'", "'unsafe-eval'"],
        styleSrc: ["'self'", "'unsafe-inline'", "https://fonts.googleapis.com"],
        fontSrc: ["'self'", "https://fonts.gstatic.com"],
        imgSrc: ["'self'", "data:", "https://api.dicebear.com", "https://*"],
        connectSrc: ["'self'", "https://*"],
      },
    },
  })
);

// Gzip compression for optimal page loading speeds
app.use(compression());

// Rate limiter for API routes (skipped in development mode)
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 1500, // Increased to 1500 to support real-time UI background polling
  standardHeaders: true,
  legacyHeaders: false,
  skip: () => process.env.NODE_ENV !== "production",
});
app.use("/api", limiter);

app.use(
  pinoHttp({
    logger,
    serializers: {
      req(req) {
        return {
          id: req.id,
          method: req.method,
          url: req.url?.split("?")[0],
        };
      },
      res(res) {
        return {
          statusCode: res.statusCode,
        };
      },
    },
  }),
);
app.use(
  cors({
    credentials: true,
    origin: true,
    methods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allowedHeaders: ["Content-Type", "Authorization", "Accept"],
  }),
);
app.use(cookieParser());
app.use(express.json({ limit: "2mb" }));
app.use(express.urlencoded({ extended: true, limit: "2mb" }));
app.use(authMiddleware);

app.use("/api", router);

// Centralized API error handling (Zod validation -> 400, malformed JSON -> 400, unexpected -> 500)
app.use((err: any, req: Request, res: Response, _next: NextFunction) => {
  if (err instanceof ZodError) {
    res.status(400).json({
      error: "Validation error",
      details: err.issues.map((i) => ({ path: i.path.join("."), message: i.message })),
    });
    return;
  }
  if (err?.type === "entity.parse.failed" || err instanceof SyntaxError) {
    res.status(400).json({ error: "Invalid JSON request body" });
    return;
  }
  const status = typeof err?.status === "number" ? err.status : 500;
  req.log?.error({ err }, "Unhandled API error");
  if (res.headersSent) return;
  res.status(status).json({
    error: status >= 500 && process.env.NODE_ENV === "production"
      ? "Internal server error"
      : err?.message || "Internal server error",
  });
});

// Serve static frontend assets in production (for unified deployments on Render/Railway/VPS)
if (process.env.NODE_ENV === "production") {
  const publicPath = path.resolve(globalThis.__dirname || "", "../../connecting-neighbors/dist/public");
  // Cache static assets securely for 1 year
  app.use(
    express.static(publicPath, {
      maxAge: "1y",
      immutable: true,
    })
  );
  app.get("{/*any}", (req: any, res: any) => {
    if (req.path.startsWith("/api")) {
      res.status(404).json({ error: "API route not found" });
      return;
    }
    res.sendFile(path.join(publicPath, "index.html"));
  });
}

export default app;
