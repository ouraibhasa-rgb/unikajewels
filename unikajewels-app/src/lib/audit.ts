/**
 * Audit Logger — Records admin actions for compliance
 * Used via Prisma middleware or explicit calls
 */

import prisma from "./prisma";
import type { Prisma } from "@prisma/client";

interface AuditLogEntry {
  userId: string;
  action: "CREATE" | "UPDATE" | "DELETE";
  entity: string;
  entityId: string;
  changes?: Record<string, unknown>;
  ipAddress?: string;
  userAgent?: string;
}

/**
 * Create an audit log entry
 */
export async function createAuditLog(entry: AuditLogEntry) {
  try {
    await prisma.auditLog.create({
      data: {
        userId: entry.userId,
        action: entry.action,
        entity: entry.entity,
        entityId: entry.entityId,
        changes: (entry.changes || {}) as Prisma.InputJsonValue,
        ipAddress: entry.ipAddress,
        userAgent: entry.userAgent,
      },
    });
  } catch (error) {
    // Log but don't throw — audit failures shouldn't break operations
    console.error("[AuditLog] Failed to create entry:", error);
  }
}

/**
 * Get audit logs for a specific entity
 */
export async function getAuditLogs(
  entity: string,
  entityId: string,
  limit = 50
) {
  return prisma.auditLog.findMany({
    where: { entity, entityId },
    orderBy: { createdAt: "desc" },
    take: limit,
    include: {
      user: {
        select: { id: true, name: true, email: true },
      },
    },
  });
}

/**
 * Get all audit logs for admin dashboard
 */
export async function getAllAuditLogs(params: {
  page?: number;
  limit?: number;
  entity?: string;
  userId?: string;
  action?: string;
}) {
  const { page = 1, limit = 50, entity, userId, action } = params;
  const skip = (page - 1) * limit;

  const where: Record<string, unknown> = {};
  if (entity) where.entity = entity;
  if (userId) where.userId = userId;
  if (action) where.action = action;

  const [logs, total] = await Promise.all([
    prisma.auditLog.findMany({
      where,
      orderBy: { createdAt: "desc" },
      take: limit,
      skip,
      include: {
        user: {
          select: { id: true, name: true, email: true },
        },
      },
    }),
    prisma.auditLog.count({ where }),
  ]);

  return { logs, total, page, totalPages: Math.ceil(total / limit) };
}
