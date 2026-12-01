import type { ComponentType } from 'react';
import { useId } from 'react';
import type { Plan } from '../api/businesses';
import { BagIcon, BarcodeIcon, CheckIcon, UtensilsIcon } from '../ui/icons';
import styles from './PlanChoice.module.css';

type Option = {
  value: Plan | 'handel';
  title: string;
  text: string;
  Icon: ComponentType<{ size?: number }>;
  /** Noch nicht zu haben: steht da, damit klar ist, was kommt, lässt sich aber nicht wählen. */
  soon?: boolean;
};

const OPTIONS: Option[] = [
  {
    value: 'imbiss',
    title: 'Imbiss',
    text: 'Bonieren und sofort kassieren. Für Imbiss, Kebap, Café zum Mitnehmen.',
    Icon: BagIcon,
  },
  {
    value: 'restaurant',
    title: 'Restaurant',
    text: 'Tische, offene Bestellungen, Kellner und Handgeräte. Alles aus dem Imbiss ist dabei.',
    Icon: UtensilsIcon,
  },
  {
    value: 'handel',
    title: 'Handel',
    text: 'Strichcode, Bestand und Rückgabe.',
    Icon: BarcodeIcon,
    soon: true,
  },
];

export const PLAN_LABEL: Record<Plan, string> = {
  imbiss: 'Imbiss',
  restaurant: 'Restaurant',
};

export type PlanChoiceProps = {
  /** Name der Gruppe für Screenreader. */
  label: string;
  value: Plan | null;
  /** Ohne: nur zu lesen (Chef). */
  onChange?: (plan: Plan) => void;
  disabled?: boolean;
};

/**
 * Das Angebot als große Wahlflächen (echte Auswahlknöpfe: ein Tab-Halt, Pfeiltasten). Die gewählte Fläche trägt den
 * Rahmen der Akzentfarbe und ein Häkchen, nicht nur die Farbe. Handel steht als "Kommt bald" da und ist gesperrt.
 */
export function PlanChoice({ label, value, onChange, disabled = false }: PlanChoiceProps) {
  const name = useId();
  const readOnly = onChange === undefined;
  return (
    // Die Hülle misst die eigene Breite: im schmalen Dialog untereinander, auf der breiten Seite nebeneinander.
    <div className={styles.frame}>
      <div role="radiogroup" aria-label={label} aria-readonly={readOnly || undefined} className={styles.group}>
        {OPTIONS.map(({ value: v, title, text, Icon, soon }) => {
          const checked = v === value;
          // Nur zu lesen: die gewählte Fläche bleibt fokussierbar, damit der Screenreader sie vorliest.
          const locked = soon || disabled || (readOnly && !checked);
          return (
            <label key={v} className={[styles.tile, soon ? styles.soon : '', readOnly ? styles.readOnly : ''].join(' ')}>
              <input
                type="radio"
                className={styles.input}
                name={name}
                value={v}
                checked={checked}
                disabled={locked}
                onChange={() => {
                  if (!soon && onChange) onChange(v as Plan);
                }}
                data-plan={v}
              />
              <span className={styles.icon} aria-hidden="true">
                <Icon size={24} />
              </span>
              <span className={styles.body}>
                <span className={styles.title}>
                  {title}
                  {soon && <span className={styles.badge}>Kommt bald</span>}
                </span>
                <span className={styles.text}>{text}</span>
              </span>
              <span className={styles.check} aria-hidden="true">
                {checked && <CheckIcon size={22} />}
              </span>
            </label>
          );
        })}
      </div>
    </div>
  );
}
