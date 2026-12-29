import type pg from 'pg';
import { z } from 'zod';
import { nextChangeSeq } from '../db/tenant.js';
import type { EntryContext, EntryResult } from './push.js';
import { invalid } from './push_schema.js';

/** Die 14 Buchstaben der Allergene in ihrer festen Reihenfolge (wie `allergenLetters` am Tablet). */
export const ALLERGEN_LETTERS = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'L', 'M', 'N', 'O', 'P', 'R'] as const;
export type AllergenLetter = (typeof ALLERGEN_LETTERS)[number];

export type ItemField =
  | 'priceCents'
  | 'inSale'
  | 'favorite'
  | 'depositCents'
  | 'tags'
  | 'allergens'
  | 'name'
  | 'taxPercent'
  | 'categoryId'
  | 'archived';

/** Spalte des Werts und Vorsilbe der Spalte des Zeitpunkts (`<Vorsilbe>_changed_at`) je Feld. */
const COLUMNS: Record<ItemField, { value: string; changedAt: string }> = {
  priceCents: { value: 'price_cents', changedAt: 'price_changed_at' },
  inSale: { value: 'in_sale', changedAt: 'in_sale_changed_at' },
  favorite: { value: 'favorite', changedAt: 'favorite_changed_at' },
  depositCents: { value: 'deposit_cents', changedAt: 'deposit_changed_at' },
  tags: { value: 'tags', changedAt: 'tags_changed_at' },
  allergens: { value: 'allergens', changedAt: 'allergens_changed_at' },
  name: { value: 'name', changedAt: 'name_changed_at' },
  taxPercent: { value: 'tax_percent', changedAt: 'tax_changed_at' },
  categoryId: { value: 'category_id', changedAt: 'category_changed_at' },
  archived: { value: 'archived', changedAt: 'archived_changed_at' },
};

/**
 * Die Allergene, wie sie in der Spalte stehen: `null` bleibt `null` (nicht erfasst), `[]` wird `''` (keine), sonst die
 * Buchstaben ohne Doppelte in der Reihenfolge von ALLERGEN_LETTERS mit Komma (`['G', 'A']` wird `'A,G'`).
 */
export function encodeAllergens(letters: readonly string[] | null): string | null {
  if (letters === null) return null;
  return ALLERGEN_LETTERS.filter((l) => letters.includes(l)).join(',');
}

/** Der Wert der Spalte für den Abruf: `null` bleibt `null`, `''` wird `[]`, sonst die Liste der Buchstaben. */
export function decodeAllergens(stored: string | null): string[] | null {
  if (stored === null) return null;
  return stored === '' ? [] : stored.split(',');
}

/** Der Wert, wie er in der Spalte des Feldes steht. */
function storedValue(field: ItemField, value: unknown): unknown {
  if (field === 'tags') return [...new Set(value as string[])].sort().join(',');
  if (field === 'allergens') return encodeAllergens(value as string[] | null);
  return value;
}

/**
 * Setzt ein Feld eines Artikels, wenn `changedAt` später ist als der Zeitpunkt, an dem das Feld zuletzt geändert wurde
 * (pro Feld gewinnt die spätere Änderung). Bei gleichem Zeitpunkt gewinnt ein anderer Wert (der spätere Eintrag derselben
 * Sekunde), derselbe Wert bleibt `older`, damit ein wiederholtes Paket nichts ändert. Gesetzt: der Artikel bekommt eine neue
 * Änderungs-Nummer. Älter mit anderem Wert: Wert und Zeitpunkt bleiben, aber die Änderungs-Nummer steigt, damit das Holen
 * den Wert des Servers zurück ans Tablet bringt. Nur innerhalb von withBusinessWrite aufrufen.
 * `value` muss zum Feld passen (Tags: Liste der Kennzeichen; Allergene: Liste der Buchstaben oder `null`). Beim Vergleich
 * "derselbe Wert" sind `null` (nicht erfasst) und `''` (keine) verschieden.
 */
export async function applyItemField(
  c: pg.PoolClient,
  businessId: string,
  itemId: string,
  field: ItemField,
  value: unknown,
  changedAt: Date,
): Promise<'applied' | 'older' | 'unknown_item'> {
  const col = COLUMNS[field];
  const current = await c.query<{ value: unknown; changed_at: Date }>(
    `select ${col.value} as value, ${col.changedAt} as changed_at from items where business_id = $1 and id = $2 for update`,
    [businessId, itemId],
  );
  const row = current.rows[0];
  if (!row) return 'unknown_item';
  const stored = storedValue(field, value);
  const same = row.value === stored;
  const diff = changedAt.getTime() - row.changed_at.getTime();
  if (diff < 0 || (diff === 0 && same)) {
    if (!same) {
      await c.query('update items set change_seq = $3 where business_id = $1 and id = $2', [businessId, itemId, await nextChangeSeq(c)]);
    }
    return 'older';
  }
  await c.query(
    `update items set ${col.value} = $3, ${col.changedAt} = $4, change_seq = $5 where business_id = $1 and id = $2`,
    [businessId, itemId, stored, changedAt, await nextChangeSeq(c)],
  );
  return 'applied';
}

const cents = z.number().int().min(0).max(2_000_000_000);
/** Name eines Artikels oder einer Kategorie vom Tablet: ohne Leerzeichen am Rand 1 bis 120 Zeichen. */
export const catalogName = z.string().trim().min(1).max(120);
/** Die Steuersätze der Kassa (wie TaxPercent in parse_menu.ts). */
export const taxPercent = z.union([z.literal(20), z.literal(10), z.literal(13), z.literal(0), z.literal(19)]);
const change = z.object({ itemId: z.string().min(1).max(200), changedAt: z.iso.datetime().transform((s) => new Date(s)) });
const itemChangeEntry = z.object({
  change: z.discriminatedUnion('field', [
    change.extend({ field: z.literal('priceCents'), value: cents }),
    change.extend({ field: z.literal('depositCents'), value: cents }),
    change.extend({ field: z.literal('inSale'), value: z.boolean() }),
    change.extend({ field: z.literal('favorite'), value: z.boolean() }),
    change.extend({ field: z.literal('tags'), value: z.array(z.enum(['vegan', 'spicy'])).max(2) }),
    change.extend({ field: z.literal('allergens'), value: z.array(z.enum(ALLERGEN_LETTERS)).max(14).nullable() }),
    change.extend({ field: z.literal('name'), value: catalogName }),
    change.extend({ field: z.literal('taxPercent'), value: taxPercent }),
    change.extend({ field: z.literal('categoryId'), value: z.string().min(1).max(200) }),
    change.extend({ field: z.literal('archived'), value: z.boolean() }),
  ]),
});

/** Ob es die Kategorie im Betrieb gibt (auch stillgelegt). */
export async function categoryExists(c: pg.PoolClient, businessId: string, categoryId: string): Promise<boolean> {
  const r = await c.query('select 1 from categories where business_id = $1 and id = $2', [businessId, categoryId]);
  return r.rowCount === 1;
}

/**
 * Liegt ein aktiver Artikel in einer stillgelegten Kategorie (ein anderes Gerät hat sie inzwischen entfernt), kommt die
 * Kategorie zurück, sonst wäre der Artikel auf keinem Gerät zu sehen. Nur innerhalb von withBusinessWrite aufrufen.
 */
export async function reviveCategoryOf(c: pg.PoolClient, businessId: string, itemId: string, at: Date): Promise<void> {
  const r = await c.query<{ category_id: string }>(
    `select i.category_id from items i join categories k on k.business_id = i.business_id and k.id = i.category_id
      where i.business_id = $1 and i.id = $2 and not i.archived and k.archived`,
    [businessId, itemId],
  );
  const categoryId = r.rows[0]?.category_id;
  if (categoryId === undefined) return;
  await c.query(
    `update categories set archived = false, archived_changed_at = greatest(archived_changed_at, $3), change_seq = $4
      where business_id = $1 and id = $2`,
    [businessId, categoryId, at, await nextChangeSeq(c)],
  );
}

/** Eine Änderung vom Tablet. Eine Uhr in der Zukunft gilt als jetzt, damit sie nicht für immer gewinnt. */
export async function handleItemChange(c: pg.PoolClient, ctx: EntryContext, body: unknown): Promise<EntryResult> {
  const parsed = itemChangeEntry.safeParse(body);
  if (!parsed.success) return invalid(parsed.error);
  const v = parsed.data.change;
  const changedAt = v.changedAt.getTime() > ctx.at.getTime() ? ctx.at : v.changedAt;
  if (v.field === 'categoryId' && !(await categoryExists(c, ctx.register.businessId, v.value))) {
    return { status: 'rejected', reason: 'unknown_category' };
  }
  const outcome = await applyItemField(c, ctx.register.businessId, v.itemId, v.field, v.value, changedAt);
  if (outcome === 'applied' && (v.field === 'categoryId' || v.field === 'archived')) {
    await reviveCategoryOf(c, ctx.register.businessId, v.itemId, ctx.at);
  }
  return outcome === 'unknown_item' ? { status: 'rejected', reason: 'unknown_item' } : { status: 'accepted' };
}
