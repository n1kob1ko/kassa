-- Stufe 4a: das Protokoll der Bestellungen nimmt die Art handed_over an (ein Tisch geht von einer Person an eine andere).

-- Nur die Prüfung der Art wird ersetzt (der Name ist der vorgegebene aus 0006: Tabelle, Spalte, check). Keine Zeile ändert sich,
-- Zeilen-Schutz, Trigger und Rechte bleiben wie in 0006; die Tabelle ist klein, die Prüfung der alten Zeilen dauert nicht lange.
alter table order_events drop constraint order_events_kind_check;
alter table order_events add constraint order_events_kind_check check (kind in ('opened', 'round', 'line_cancelled', 'interim_printed',
                                                                                'moved', 'paid', 'payment_voided', 'reopened', 'closed',
                                                                                'course_called', 'handed_over'));
