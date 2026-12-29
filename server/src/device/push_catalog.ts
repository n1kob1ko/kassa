// 1.22.0: Artikel und Kategorien, die der Chef am Tablet anlegt oder ändert
// (Spec docs/superpowers/specs/2026-12-29-artikel-selbst-verwalten-design.md, Abschnitt 8).
// Anlegen ist wiederholbar: gibt es die Kennung schon, ist der Eintrag angenommen und ändert nichts. Was danach am
// Artikel geändert wird, kommt als `item_change` pro Feld (später gewinnt).

import type pg from 'pg';
import { z } from 'zod';
import { nextChangeSeq } from '../db/tenant.js';
import { MAX_CENTS } from '../menu/import_menu.js';
import type { EntryContext, EntryResult } from './push.js';
import { invalid } from './push_schema.js';
import { catalogName, categoryExists, reviveCategoryOf, taxPercent } from './push_item_change.js';

const id = z.string().min(1).max(200);
const cents = z.number().int().min(0).max(MAX_CENTS);
const time = z.iso.datetime().transform((s) => new Date(s));
const position = z.number().int().min(0).max(2_000_000_000);

const itemCreateEntry = z.object({
  item: z.object({
    id,
    name: catalogName,
    priceCents: cents,
    categoryId: id,
    taxPercent,
    depositCents: cents,
    tags: z.array(z.enum(['vegan', 'spicy'])).max(2),
    position,
    createdAt: time,
  }),
});

const categoryCreateEntry = z.object({
  category: z.object({ id, name: catalogName, position, createdAt: time }),
});

const categoryChangeEntry = z.object({
  change: z.discriminatedUnion('field', [
    z.object({ categoryId: id, field: z.literal('name'), value: catalogName, changedAt: time }),
    z.object({ categoryId: id, field: z.literal('archived'), value: z.boolean(), changedAt: time }),
  ]),
});

/** Ein Zeitpunkt vom Tablet in der Zukunft gilt als jetzt, damit er nicht für immer gewinnt. */
const notAfter = (t: Date, now: Date) => (t.getTime() > now.getTime() ? now : t);

/** Ein neuer Artikel vom Tablet, mit `origin = 'kassa'`, im Verkauf, kein Favorit, Allergene nicht erfasst. */
export async function handleItemCreate(c: pg.PoolClient, ctx: EntryContext, body: unknown): Promise<EntryResult> {
  const parsed = itemCreateEntry.safeParse(body);
  if (!parsed.success) return invalid(parsed.error);
  const v = parsed.data.item;
  const businessId = ctx.register.businessId;
  const at = notAfter(v.createdAt, ctx.at);
  const exists = await c.query('select 1 from items where business_id = $1 and id = $2', [businessId, v.id]);
  if (exists.rowCount === 1) return { status: 'accepted' };
  if (!(await categoryExists(c, businessId, v.categoryId))) return { status: 'rejected', reason: 'unknown_category' };
  await c.query(
    `insert into items (business_id, id, name, price_cents, category_id, tax_percent, deposit_cents, tags, position,
                        origin, change_seq, price_changed_at, in_sale_changed_at, favorite_changed_at,
                        deposit_changed_at, tags_changed_at, allergens_changed_at, name_changed_at, tax_changed_at,
                        category_changed_at, archived_changed_at)
     values ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'kassa', $10, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11)`,
    [
      businessId,
      v.id,
      v.name,
      v.priceCents,
      v.categoryId,
      v.taxPercent,
      v.depositCents,
      [...new Set(v.tags)].sort().join(','),
      v.position,
      await nextChangeSeq(c),
      at,
    ],
  );
  await reviveCategoryOf(c, businessId, v.id, ctx.at);
  return { status: 'accepted' };
}

/** Eine neue Kategorie vom Tablet, mit `origin = 'kassa'`. */
export async function handleCategoryCreate(c: pg.PoolClient, ctx: EntryContext, body: unknown): Promise<EntryResult> {
  const parsed = categoryCreateEntry.safeParse(body);
  if (!parsed.success) return invalid(parsed.error);
  const v = parsed.data.category;
  const businessId = ctx.register.businessId;
  if (await categoryExists(c, businessId, v.id)) return { status: 'accepted' };
  const at = notAfter(v.createdAt, ctx.at);
  await c.query(
    `insert into categories (business_id, id, name, position, origin, change_seq, name_changed_at, archived_changed_at)
     values ($1, $2, $3, $4, 'kassa', $5, $6, $6)`,
    [businessId, v.id, v.name, v.position, await nextChangeSeq(c), at],
  );
  return { status: 'accepted' };
}

const CATEGORY_COLUMNS = {
  name: { value: 'name', changedAt: 'name_changed_at' },
  archived: { value: 'archived', changedAt: 'archived_changed_at' },
} as const;

/**
 * Setzt ein Feld einer Kategorie nach derselben Regel wie `applyItemField`: die spätere Änderung gewinnt; gleicher
 * Zeitpunkt mit anderem Wert gewinnt; älter mit anderem Wert erhöht nur die Änderungs-Nummer, damit das Holen den Wert des
 * Servers zurückbringt. Nur innerhalb von withBusinessWrite aufrufen.
 */
export async function applyCategoryField(
  c: pg.PoolClient,
  businessId: string,
  categoryId: string,
  field: keyof typeof CATEGORY_COLUMNS,
  value: string | boolean,
  changedAt: Date,
): Promise<'applied' | 'older' | 'unknown_category'> {
  const col = CATEGORY_COLUMNS[field];
  const row = (
    await c.query<{ value: unknown; changed_at: Date }>(
      `select ${col.value} as value, ${col.changedAt} as changed_at from categories where business_id = $1 and id = $2 for update`,
      [businessId, categoryId],
    )
  ).rows[0];
  if (!row) return 'unknown_category';
  const same = row.value === value;
  const diff = changedAt.getTime() - row.changed_at.getTime();
  // Eine Kategorie mit aktiven Artikeln bleibt sichtbar (ein anderes Gerät hat inzwischen einen Artikel hineingelegt):
  // wie eine ältere Änderung, das Holen bringt dem Gerät die Kategorie zurück.
  const blocked = field === 'archived' && value === true && !same && (await hasActiveItems(c, businessId, categoryId));
  if (blocked || diff < 0 || (diff === 0 && same)) {
    if (!same) {
      await c.query('update categories set change_seq = $3 where business_id = $1 and id = $2', [
        businessId,
        categoryId,
        await nextChangeSeq(c),
      ]);
    }
    return 'older';
  }
  await c.query(
    `update categories set ${col.value} = $3, ${col.changedAt} = $4, change_seq = $5 where business_id = $1 and id = $2`,
    [businessId, categoryId, value, changedAt, await nextChangeSeq(c)],
  );
  return 'applied';
}

async function hasActiveItems(c: pg.PoolClient, businessId: string, categoryId: string): Promise<boolean> {
  const r = await c.query('select 1 from items where business_id = $1 and category_id = $2 and not archived limit 1', [
    businessId,
    categoryId,
  ]);
  return (r.rowCount ?? 0) > 0;
}

/** Name oder Stilllegen einer Kategorie vom Tablet. */
export async function handleCategoryChange(c: pg.PoolClient, ctx: EntryContext, body: unknown): Promise<EntryResult> {
  const parsed = categoryChangeEntry.safeParse(body);
  if (!parsed.success) return invalid(parsed.error);
  const v = parsed.data.change;
  const outcome = await applyCategoryField(
    c,
    ctx.register.businessId,
    v.categoryId,
    v.field,
    v.value,
    notAfter(v.changedAt, ctx.at),
  );
  return outcome === 'unknown_category' ? { status: 'rejected', reason: 'unknown_category' } : { status: 'accepted' };
}
