import type pg from 'pg';
import { z } from 'zod';
import { writeServerReport } from '../reports.js';
import type { EntryContext, EntryResult } from './push.js';
import { noNul } from './push_customer.js';
import { invalid } from './push_schema.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const uuid = z.string().regex(UUID).transform((s) => s.toLowerCase());
const text = noNul.pipe(z.string().max(2000));

/** Die Arten der Einträge im Protokoll einer Bestellung, wie am Tablet (`OrderEventKind` in `order.dart`). */
export const ORDER_EVENT_KINDS = [
  'opened',
  'round',
  'line_cancelled',
  'interim_printed',
  'moved',
  'paid',
  'payment_voided',
  'reopened',
  'closed',
  'course_called',
  'handed_over',
] as const;

/** Höchstens so groß dürfen die Einzelheiten eines Eintrags sein: Länge des JSON-Texts in Byte (UTF-8). */
export const MAX_DETAILS_BYTES = 64 * 1024;

/** Ob irgendwo in [value] ein NUL-Zeichen steht, in einem Schlüssel oder einem Text (jsonb nimmt es nicht). */
function hasNul(value: unknown): boolean {
  if (typeof value === 'string') return value.includes('\u0000');
  if (Array.isArray(value)) return value.some(hasNul);
  if (typeof value === 'object' && value !== null) {
    return Object.entries(value).some(([k, v]) => k.includes('\u0000') || hasNul(v));
  }
  return false;
}

/** Die Einzelheiten: ein Objekt (keine Liste, kein Text), ohne NUL, höchstens 64 KB als JSON. Inhalt prüft der Server nicht. */
const details = z
  .record(z.string(), z.unknown())
  .refine((d) => !hasNul(d), 'NUL-Zeichen')
  .refine((d) => Buffer.byteLength(JSON.stringify(d), 'utf8') <= MAX_DETAILS_BYTES, 'Einzelheiten über 64 KB');

// Der Eintrag ist flach: `{seq, kind, orderId, eventSeq, …}`. Unbekannte Felder werden überlesen.
const orderEventEntry = z.object({
  orderId: uuid,
  eventSeq: z.number().int().min(1).max(2_000_000_000),
  at: z.iso.datetime().transform((s) => new Date(s)),
  businessDayId: uuid,
  staffId: text,
  staffName: text,
  event: z.enum(ORDER_EVENT_KINDS),
  details,
});

/**
 * Ein Eintrag im Protokoll einer Bestellung: wird angefügt, nie geändert. Der Server prüft nur die Form, keinen Bon,
 * keinen Tag und keinen Artikel. Der Schlüssel ist (Betrieb, Kassa, Bestellung, laufende Nummer). Derselbe Eintrag noch
 * einmal (alle Felder gleich, `details` als Wert verglichen) ist `duplicate`; anderer Inhalt unter demselben Schlüssel ist
 * `conflict` mit Bericht, der gespeicherte Eintrag bleibt.
 */
export async function handleOrderEvent(c: pg.PoolClient, ctx: EntryContext, body: unknown): Promise<EntryResult> {
  const parsed = orderEventEntry.safeParse(body);
  if (!parsed.success) return invalid(parsed.error);
  const v = parsed.data;
  const businessId = ctx.register.businessId;
  const registerId = ctx.register.id;
  const detailsJson = JSON.stringify(v.details);
  const inserted = await c.query(
    `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details,
                               received_at)
     values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10::jsonb, $11) on conflict do nothing`,
    [businessId, registerId, v.orderId, v.eventSeq, v.at, v.businessDayId, v.staffId, v.staffName, v.event, detailsJson, ctx.at],
  );
  if (inserted.rowCount === 1) return { status: 'accepted' };
  // jsonb vergleicht nach Wert: die Reihenfolge der Schlüssel spielt keine Rolle.
  const same = await c.query(
    `select 1 from order_events
      where business_id = $1 and register_id = $2 and order_id = $3 and seq = $4
        and at = $5 and business_day_id = $6 and staff_id = $7 and staff_name = $8 and kind = $9 and details = $10::jsonb`,
    [businessId, registerId, v.orderId, v.eventSeq, v.at, v.businessDayId, v.staffId, v.staffName, v.event, detailsJson],
  );
  if (same.rowCount === 1) return { status: 'duplicate' };
  await writeServerReport(
    c,
    { businessId, registerId, kind: 'order_event_conflict', content: { orderId: v.orderId, eventSeq: v.eventSeq } },
    ctx.at,
    ctx.log,
  );
  return { status: 'rejected', reason: 'conflict' };
}
