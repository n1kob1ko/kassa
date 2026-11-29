-- Stufe 2: Bon v: 4 aus einer offenen Bestellung und das Protokoll der Bestellungen (Eintrag order_event).

-- Alte Bons bleiben ohne Bestellung: ADD COLUMN ohne Vorgabe ändert keine Zeile (nur der Katalog, keine lange Sperre),
-- der Trigger receipts_immutable bleibt an.
alter table receipts add column order_id uuid, add column order_name text;

-- Das Protokoll einer Bestellung, ein Eintrag je (Kassa, Bestellung, laufende Nummer). Der Server prüft nur die Form:
-- kein Fremdschlüssel auf Tage oder Bons, ein Eintrag kann vor dem Tag oder dem Bon ankommen.
create table order_events (
  business_id uuid not null references businesses (id),
  register_id uuid not null,
  order_id uuid not null,
  seq int not null,
  at timestamptz not null,
  business_day_id uuid not null,
  staff_id text not null,
  staff_name text not null,
  kind text not null check (kind in ('opened', 'round', 'line_cancelled', 'interim_printed', 'moved', 'paid',
                                     'payment_voided', 'reopened', 'closed')),
  details jsonb not null,
  received_at timestamptz not null default now(),
  primary key (business_id, register_id, order_id, seq)
);

-- Die Sperre pro Betrieb, wie in 0002 und 0005.
alter table order_events enable row level security;
alter table order_events force row level security;
create policy business_isolation on order_events for all
  using (business_id = nullif(current_setting('app.business_id', true), '')::uuid)
  with check (business_id = nullif(current_setting('app.business_id', true), '')::uuid);

-- Nur anfügen: derselbe Trigger wie bei receipts und voucher_movements.
create trigger order_events_immutable before update or delete on order_events for each row execute function reject_change();

-- Rechte für den Dienst: lesen und anfügen, wie bei voucher_movements.
grant select, insert on order_events to kassa_app;
