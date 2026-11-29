import type { UseQueryResult } from '@tanstack/react-query';
import { createElement } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, test } from 'vitest';
import type { ApiError } from '../api/client';
import type { ReceiptDetail, ReceiptHead } from '../api/receipts';
import { ReceiptDetailView } from './ReceiptDetail';
import { ReceiptNumber } from './ReceiptsPage';

// Stufe 2: ein Bon aus einer Bestellung trägt ihren Namen ("Tisch 5"), in der Liste klein bei der Nummer, im Detail als
// eigene Zeile "Bestellung: Tisch 5". Ohne Bestellung steht nichts da. Der Name ist Text vom Tablet, nie HTML.

const head: ReceiptHead = {
  id: 'r1',
  number: 12,
  registerName: 'Kassa 1',
  createdAt: '2026-11-27T11:00:00Z',
  kind: 'sale',
  staffName: 'Anna',
  totalCents: 2980,
  paymentKind: 'cash',
  voucherCents: 0,
  paymentKinds: ['cash'],
  test: false,
  voided: false,
  orderId: null,
  orderName: null,
};

function renderDetail(r: Partial<ReceiptDetail>): string {
  const receipt: ReceiptDetail = {
    ...head,
    goodsCents: 2980,
    depositCents: 0,
    lines: [],
    payments: [],
    vouchers: [],
    tipCents: 0,
    discountCents: 0,
    discount: null,
    voidsReceiptId: null,
    voidedByReceiptId: null,
    rksv: null,
    ...r,
  };
  const query = { data: receipt, isError: false } as unknown as UseQueryResult<ReceiptDetail, ApiError>;
  return renderToStaticMarkup(createElement(ReceiptDetailView, { businessId: 'b', query, linkTo: () => ({ to: '/', state: null }) }));
}

const renderNumber = (r: Partial<ReceiptHead>) => renderToStaticMarkup(createElement(ReceiptNumber, { receipt: { ...head, ...r } }));

function byTestId(html: string, id: string): string[] {
  return [...html.matchAll(new RegExp(`data-testid="${id}"[^>]*>([^<]*)<`, 'g'))].map((m) => m[1] as string);
}

const text = (html: string) => html.replace(/<[^>]+>/g, '');

describe('Name der Bestellung', () => {
  test('Liste: "Tisch 5" klein bei der Bon-Nummer', () => {
    const html = renderNumber({ orderId: 'o1', orderName: 'Tisch 5' });
    expect(byTestId(html, 'order-name')).toEqual(['Tisch 5']);
    expect(text(html)).toBe('Bon 12 Tisch 5');
  });

  test('Liste: ohne Bestellung nur die Nummer, wie bisher', () => {
    expect(renderNumber({})).not.toContain('order-name');
    expect(text(renderNumber({}))).toBe('Bon 12');
    // Ein Bon aus der Zeit vor 1.13.0, ohne die zwei Felder.
    const { orderId: _o, orderName: _n, ...old } = head;
    expect(text(renderToStaticMarkup(createElement(ReceiptNumber, { receipt: old })))).toBe('Bon 12');
  });

  test('Detail: eigene Zeile "Bestellung: Tisch 5" unter Datum, Kassa und Mitarbeiter', () => {
    const html = renderDetail({ orderId: 'o1', orderName: 'Tisch 5' });
    expect(byTestId(html, 'order-name')).toEqual(['Bestellung: Tisch 5']);
    expect(html.indexOf('Kassa 1')).toBeLessThan(html.indexOf('Bestellung: Tisch 5'));
  });

  test('Detail: ohne Bestellung keine Zeile', () => {
    const html = renderDetail({});
    expect(html).not.toContain('order-name');
    expect(html).not.toContain('Bestellung');
  });

  test('Name mit "<script>" steht als Text da, in Liste und Detail', () => {
    const name = '<script>alert(1)</script>';
    for (const html of [renderNumber({ orderId: 'o1', orderName: name }), renderDetail({ orderId: 'o1', orderName: name })]) {
      expect(html).toContain('&lt;script&gt;alert(1)&lt;/script&gt;');
      expect(html).not.toMatch(/<script/i);
    }
  });
});
