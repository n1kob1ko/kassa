import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { count } from '../format';
import { api, ApiError } from './client';
import { isAbort, uploadImage, type Picture, type UploadedFile, type UploadOptions } from './files';
import { itemsKey } from './items';
import { translationsKey } from './translations';

/** Das Angebot des Betriebs. `null`: noch nicht festgelegt, dann wählt der Chef am Tablet selbst. */
export type Plan = 'imbiss' | 'restaurant';

export type BusinessSummary = {
  id: string;
  name: string;
  plan: Plan | null;
  counts: { items: number; staff: number; registers: number };
};

export type Business = {
  id: string;
  name: string;
  addressLines: string[];
  vatId: string | null;
  receiptFooter: string | null;
  plan: Plan | null;
  /** Das Logo des Betriebs, oder keines. */
  logo: Picture | null;
  counts: { categories: number; items: number; templates: number; staff: number; registers: number };
};

export type Category = { id: string; name: string; itemCount: number; archived: boolean };
export type BusinessDetail = { business: Business; categories: Category[] };

type Counts = { added: number; changed: number; archived: number };
/** `translations`: wie viele Namen der Speisekarte durch die Datei eine andere Übersetzung bekamen. */
export type ImportSummary = { categories: Counts; items: Counts; templates: Counts; translations: number };

export const BUSINESSES_KEY = ['businesses'] as const;
export const businessKey = (id: string) => ['business', id] as const;

export function useBusinesses() {
  return useQuery<BusinessSummary[], ApiError>({
    queryKey: BUSINESSES_KEY,
    queryFn: async () => (await api.get<{ businesses: BusinessSummary[] }>('/api/admin/businesses')).businesses,
  });
}

export function useBusiness(id: string) {
  return useQuery<BusinessDetail, ApiError>({
    queryKey: businessKey(id),
    queryFn: () => api.get<BusinessDetail>(`/api/admin/businesses/${encodeURIComponent(id)}`),
  });
}

/** Speisekarten-Datei als Text an die Schnittstelle: so nimmt der Server sie an. */
export function useCreateBusiness() {
  const queryClient = useQueryClient();
  return useMutation<{ business: { id: string; name: string } }, ApiError, { menuFile: string; plan: Plan }>({
    mutationFn: ({ menuFile, plan }) => api.post('/api/admin/businesses', { menuFile, plan }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: BUSINESSES_KEY }),
  });
}

export function useReimportMenu(id: string) {
  const queryClient = useQueryClient();
  return useMutation<{ summary: ImportSummary; ignoredStaff: number }, ApiError, string>({
    mutationFn: (menuFile) => api.post(`/api/admin/businesses/${encodeURIComponent(id)}/menu`, { menuFile }),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: businessKey(id) }),
        queryClient.invalidateQueries({ queryKey: BUSINESSES_KEY }),
        // Die Liste der Speisekarte: Preise, Namen und "Stillgelegt" kommen aus der Datei.
        queryClient.invalidateQueries({ queryKey: itemsKey(id), exact: true }),
        // Die Datei kann Übersetzungen mitbringen, und neue Namen fehlen noch in jeder Sprache.
        queryClient.invalidateQueries({ queryKey: translationsKey(id), exact: true }),
      ]);
    },
  });
}

/** Neu, geändert, stillgelegt: die Summe über Kategorien, Artikel und Vorlagen; dazu die Übersetzungen, wenn welche kamen. */
export function summaryText(s: ImportSummary): string {
  const sum = (key: keyof Counts) => s.categories[key] + s.items[key] + s.templates[key];
  const text = `${sum('added')} neu, ${sum('changed')} geändert, ${sum('archived')} stillgelegt`;
  return s.translations > 0 ? `${text}, ${count(s.translations, 'Name', 'Namen')} übersetzt` : text;
}

function patchPlan(queryClient: ReturnType<typeof useQueryClient>, id: string, plan: Plan | null) {
  queryClient.setQueryData<BusinessDetail>(businessKey(id), (d) => (d ? { ...d, business: { ...d.business, plan } } : d));
  queryClient.setQueryData<BusinessSummary[]>(BUSINESSES_KEY, (l) => l?.map((b) => (b.id === id ? { ...b, plan } : b)));
}

/** Das Angebot festlegen (nur der Anbieter). Die Seite zeigt es sofort; scheitert es, kommt der alte Wert zurück. */
export function useSetPlan(id: string) {
  const queryClient = useQueryClient();
  return useMutation<{ plan: Plan }, ApiError, Plan, { previous: Plan | null }>({
    mutationFn: (plan) => api.put(`/api/admin/businesses/${encodeURIComponent(id)}/plan`, { plan }),
    onMutate: async (plan) => {
      await queryClient.cancelQueries({ queryKey: businessKey(id) });
      const previous = queryClient.getQueryData<BusinessDetail>(businessKey(id))?.business.plan ?? null;
      patchPlan(queryClient, id, plan);
      return { previous };
    },
    onError: (_err, _plan, context) => {
      patchPlan(queryClient, id, context?.previous ?? null);
      void queryClient.invalidateQueries({ queryKey: businessKey(id) });
    },
    onSettled: () => void queryClient.invalidateQueries({ queryKey: BUSINESSES_KEY }),
  });
}

const logoPath = (id: string) => `/api/admin/businesses/${encodeURIComponent(id)}/logo`;

function setLogo(queryClient: ReturnType<typeof useQueryClient>, id: string, logo: Picture | null) {
  queryClient.setQueryData<BusinessDetail>(businessKey(id), (d) => (d ? { ...d, business: { ...d.business, logo } } : d));
}

export type SetLogoVars = { file: Blob } & UploadOptions;

/** Das Logo hochladen (ersetzt ein vorhandenes). Die Kopfzeile und die Seite "Betrieb" zeigen es gleich danach. */
export function useSetLogo(id: string) {
  const queryClient = useQueryClient();
  return useMutation<UploadedFile, ApiError | DOMException, SetLogoVars>({
    mutationFn: ({ file, onProgress, signal }) => uploadImage(logoPath(id), file, { onProgress, signal }),
    onSuccess: (file) => setLogo(queryClient, id, { id: file.id, color: file.color }),
    onError: (err) => {
      if (isAbort(err)) void queryClient.invalidateQueries({ queryKey: businessKey(id) });
    },
  });
}

/** Das Logo entfernen, sofort überall. Scheitert es, kommt es zurück; den Grund zeigt die Seite. */
export function useRemoveLogo(id: string) {
  const queryClient = useQueryClient();
  return useMutation<void, ApiError, void, { previous: Picture | null }>({
    mutationFn: () => api.del(logoPath(id)),
    onMutate: async () => {
      await queryClient.cancelQueries({ queryKey: businessKey(id) });
      const previous = queryClient.getQueryData<BusinessDetail>(businessKey(id))?.business.logo ?? null;
      setLogo(queryClient, id, null);
      return { previous };
    },
    onError: (_err, _v, context) => {
      setLogo(queryClient, id, context?.previous ?? null);
      void queryClient.invalidateQueries({ queryKey: businessKey(id) });
    },
  });
}
