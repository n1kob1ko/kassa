-- Stufe 3b: die Allergene eines Artikels (Spec 5.3, 5.5). Kein Wert = nicht erfasst, '' = keine, sonst die Buchstaben
-- sortiert mit Komma ('A,C,G'). Der Zeitpunkt gehört dazu wie bei den anderen Feldern (später gewinnt, pro Feld).

-- Nur zwei neue Spalten: keine Zeile bekommt eine neue Änderungs-Nummer, ein Tablet holt deswegen nichts neu. Zeilen-Schutz,
-- Trigger und Rechte von items bleiben wie in 0001 und 0002.
alter table items add column allergens text;
alter table items add column allergens_changed_at timestamptz not null default now();
