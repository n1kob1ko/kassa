import { useState, type ReactNode } from 'react';
import { useRemoveLogo, useSetLogo, useSetPlan, type Plan } from '../api/businesses';
import { fileUrl, type UploadOptions } from '../api/files';
import { Button } from '../ui/Button';
import { Card } from '../ui/Card';
import { PageHeader } from '../ui/PageHeader';
import { PhotoButton } from '../ui/PhotoButton';
import { useDialogState } from '../ui/useDialogState';
import { BusinessName, useBusinessContext } from './BusinessLayout';
import { PhotoDialog } from './PhotoDialog';
import { PLAN_LABEL, PlanChoice } from './PlanChoice';
import { removeWithUndo, useSyncHint, useUploadMemory } from './useSyncHint';
import styles from './BusinessPage.module.css';

const PROVIDER_NOTE = 'Ändern kommt mit der nächsten Stufe. Bis dahin: Speisekarte neu einspielen.';
const LOGO_KEY = 'logo';
const LOGO_BUTTON = 'betrieb-logo-knopf';

/** Eine Angabe zum Lesen; fehlt sie, steht das ruhig da. */
function Fact({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className={styles.fact}>
      <dt className={styles.factLabel}>{label}</dt>
      <dd className={styles.factValue}>{children ?? <span className={styles.missing}>Nicht angegeben</span>}</dd>
    </div>
  );
}

/**
 * Karte "Angebot": Imbiss oder Restaurant. Der Anbieter tippt um, ein Chef sieht nur, was gilt. Ein Wechsel gilt
 * sofort auf der Seite; "Rückgängig" stellt den vorigen Wert wieder her (nicht festgelegt gibt es danach nicht mehr).
 */
function PlanCard({ businessId, plan, isProvider }: { businessId: string; plan: Plan | null; isProvider: boolean }) {
  const setPlan = useSetPlan(businessId);
  const hint = useSyncHint();
  // Die Wahl steht im selben Augenblick da, nicht erst, wenn die Anfrage unterwegs ist.
  const [chosen, setChosen] = useState<Plan | null>(null);
  const shown = chosen ?? plan;

  const choose = (next: Plan) => {
    if (next === shown) return;
    const previous = shown;
    setChosen(next);
    setPlan.mutate(next, {
      onSettled: () => setChosen(null),
      onSuccess: () => {
        const stays = previous === 'restaurant' && next === 'imbiss' ? ' Offene Bestellungen am Tablet bleiben, bis sie bezahlt sind.' : '';
        hint(`Angebot: ${PLAN_LABEL[next]}.${stays}`, previous ? { undo: () => setPlan.mutate(previous) } : {});
      },
    });
  };

  let note: string;
  if (shown === null) {
    note = isProvider
      ? 'Noch nicht festgelegt. Bis dahin wählt der Chef am Tablet selbst, ob die Kassa Imbiss oder Restaurant ist.'
      : 'Noch nicht festgelegt. Bis dahin wählst du am Tablet, ob die Kassa Imbiss oder Restaurant ist.';
  } else {
    note = isProvider
      ? 'Die Kassen des Betriebs richten sich danach. Im Restaurant darf der Chef einzelne Kassen auf Imbiss stellen, etwa eine Abholtheke.'
      : 'Das Angebot legt dein Anbieter fest. Im Restaurant kannst du einzelne Kassen auf Imbiss stellen, etwa eine Abholtheke.';
  }

  return (
    <Card className={[styles.card, styles.planCard].join(' ')} aria-labelledby="betrieb-angebot">
      <div className={styles.planHead}>
        <h2 id="betrieb-angebot" className={styles.cardTitle}>
          Angebot
        </h2>
        <p className={plan === null ? styles.warn : styles.note} role={plan === null ? 'status' : undefined}>
          {note}
        </p>
      </div>
      <PlanChoice label="Angebot" value={plan} onChange={isProvider ? choose : undefined} />
      {setPlan.error && (
        <p className={styles.error} role="alert">
          {setPlan.error.message}
        </p>
      )}
    </Card>
  );
}

/** Seite "Betrieb": das Angebot, das Logo (hochladen, ersetzen, entfernen) und die Angaben des Betriebs zum Lesen. */
export function BusinessPage() {
  const { detail, isProvider } = useBusinessContext();
  const { business } = detail;
  const setLogo = useSetLogo(business.id);
  const removeLogo = useRemoveLogo(business.id);
  const dialog = useDialogState();
  const hint = useSyncHint();
  const memory = useUploadMemory();
  const logo = business.logo;
  const logoFile = memory.fileOf(LOGO_KEY, logo?.id);
  const src = (id: string) => fileUrl(business.id, id);

  const upload = async (file: File, options: UploadOptions) => {
    const saved = await setLogo.mutateAsync({ file, ...options });
    memory.remember(LOGO_KEY, saved.id, file);
  };

  const address = business.addressLines.filter((l) => l.trim() !== '');

  return (
    <>
      <PageHeader title="Betrieb" subtitle={<BusinessName />} />

      <div className={styles.layout}>
        <PlanCard businessId={business.id} plan={business.plan} isProvider={isProvider} />

        <Card className={styles.card} aria-labelledby="betrieb-logo">
          <h2 id="betrieb-logo" className={styles.cardTitle}>
            Logo
          </h2>
          <div className={styles.logoRow}>
            {/* Die große Fläche ist zum Antippen da; Tastatur und Screenreader nehmen den Knopf daneben. */}
            <PhotoButton
              decorative
              size="lg"
              fit="contain"
              picture={logo}
              src={src}
              label={logo ? 'Logo ändern' : 'Logo hinzufügen'}
              onClick={() => dialog.show()}
            />
            <div className={styles.logoText}>
              <p>{logo ? 'Steht neben dem Namen des Betriebs.' : 'Noch kein Logo. Es steht dann neben dem Namen des Betriebs.'}</p>
              <p className={styles.logoHint}>JPEG, PNG oder WebP, bis 10 MB.</p>
              <Button id={LOGO_BUTTON} variant="secondary" onClick={() => dialog.show()} aria-haspopup="dialog">
                {logo ? 'Logo ändern' : 'Logo hinzufügen'}
              </Button>
            </div>
          </div>
        </Card>

        <Card className={styles.card} aria-labelledby="betrieb-angaben">
          <h2 id="betrieb-angaben" className={styles.cardTitle}>
            Angaben
          </h2>
          {isProvider && <p className={styles.note}>{PROVIDER_NOTE}</p>}
          <dl className={styles.facts}>
            <Fact label="Name">{business.name}</Fact>
            <Fact label="Adresse">
              {address.length > 0
                ? address.map((line, i) => (
                    <span key={i} className={styles.line}>
                      {line}
                    </span>
                  ))
                : null}
            </Fact>
            <Fact label="UID">{business.vatId}</Fact>
            <Fact label="Text am Bon-Ende">{business.receiptFooter}</Fact>
          </dl>
        </Card>
      </div>

      <PhotoDialog
        key={dialog.key}
        open={dialog.open}
        onClose={dialog.close}
        title="Logo"
        noun="Logo"
        fit="contain"
        current={logo}
        src={src}
        onSave={async (file, options) => {
          await upload(file, options);
          hint();
        }}
        undoable={logoFile !== undefined}
        // Die große Fläche ist nicht in der Tab-Reihe: der Fokus kommt zum beschrifteten Knopf zurück.
        returnFocus={() => document.getElementById(LOGO_BUTTON)}
        onRemove={async () => {
          if (logoFile) {
            removeWithUndo({
              remove: () => removeLogo.mutateAsync(),
              reupload: () => upload(logoFile, {}),
              message: 'Logo entfernt.',
              notify: hint,
            });
            return;
          }
          await removeLogo.mutateAsync();
          hint('Logo entfernt.');
        }}
      />
    </>
  );
}
