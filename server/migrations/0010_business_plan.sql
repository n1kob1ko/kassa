-- Angebot des Betriebs (Imbiss oder Restaurant), legt der Anbieter in der Verwaltung fest.
-- null heißt "noch nicht festgelegt": So bleibt jeder bestehende Betrieb, und seine Tablets wählen wie bisher selbst.
-- Handel kommt später mit einer eigenen Migration, die die Prüfung erweitert. Keine Zeile ändert sich.
alter table businesses add column plan text;
alter table businesses add constraint businesses_plan_check check (plan in ('imbiss', 'restaurant'));
