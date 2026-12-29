-- 1.22.0: Artikel und Kategorien am Tablet anlegen, umbenennen, Steuersatz und Kategorie ändern, stilllegen
-- (Spec docs/superpowers/specs/2026-12-29-artikel-selbst-verwalten-design.md, Abschnitt 8).
-- origin: 'menu' kam aus der Speisekarten-Datei, 'kassa' wurde am Tablet angelegt; die Datei legt 'kassa' nie still.
-- Je Feld ein Zeitpunkt wie bei Preis und Allergenen (später gewinnt, pro Feld).

-- Nur neue Spalten: keine Zeile bekommt eine neue Änderungs-Nummer. Zeilen-Schutz, Trigger und Rechte bleiben wie in
-- 0001 und 0002.
alter table items add column origin text not null default 'menu' check (origin in ('menu', 'kassa'));
alter table items add column name_changed_at timestamptz not null default now();
alter table items add column tax_changed_at timestamptz not null default now();
alter table items add column category_changed_at timestamptz not null default now();
alter table items add column archived_changed_at timestamptz not null default now();

alter table categories add column origin text not null default 'menu' check (origin in ('menu', 'kassa'));
alter table categories add column name_changed_at timestamptz not null default now();
alter table categories add column archived_changed_at timestamptz not null default now();
