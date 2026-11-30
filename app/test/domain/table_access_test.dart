import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';

const _chef = Staff(id: 'chef', name: 'Chef', role: StaffRole.chef);
const _anna = Staff(id: 'anna', name: 'Anna', role: StaffRole.staff);
const _ben = Staff(id: 'ben', name: 'Ben', role: StaffRole.staff);
const _staffIds = {'chef', 'anna', 'ben'};

void main() {
  bool open(TableAccess access, Staff staff, String ownerId) => canOpenOrder(
    access: access,
    staff: staff,
    ownerId: ownerId,
    staffIds: _staffIds,
  );

  test('all: jede Person darf jede Bestellung öffnen', () {
    for (final staff in const [_chef, _anna, _ben]) {
      for (final owner in const ['chef', 'anna', 'ben', 'weg']) {
        expect(open(TableAccess.all, staff, owner), isTrue, reason: owner);
      }
    }
  });

  test('own: Mitarbeiter nur die eigene; Chef jede', () {
    expect(open(TableAccess.own, _anna, 'anna'), isTrue);
    expect(open(TableAccess.own, _anna, 'ben'), isFalse);
    expect(open(TableAccess.own, _anna, 'chef'), isFalse);
    expect(open(TableAccess.own, _ben, 'anna'), isFalse);
    expect(open(TableAccess.own, _ben, 'ben'), isTrue);
    for (final owner in const ['chef', 'anna', 'ben']) {
      expect(open(TableAccess.own, _chef, owner), isTrue, reason: owner);
    }
  });

  test('own: gibt es die zuständige Person nicht mehr, darf jede Person '
      'öffnen', () {
    for (final staff in const [_chef, _anna, _ben]) {
      expect(open(TableAccess.own, staff, 'geloescht'), isTrue);
      // Auch ohne Kennung (eine Bestellung, die niemandem gehört).
      expect(open(TableAccess.own, staff, ''), isTrue);
    }
    // Ohne Personen am Tablet gibt es niemanden, dem etwas gehört.
    expect(
      canOpenOrder(
        access: TableAccess.own,
        staff: _anna,
        ownerId: 'ben',
        staffIds: const {},
      ),
      isTrue,
    );
  });

  test('canHandOver: wie öffnen, aber nie bei locked', () {
    for (final access in TableAccess.values) {
      for (final staff in const [_chef, _anna, _ben]) {
        for (final owner in const ['chef', 'anna', 'ben', 'weg']) {
          final mayOpen = canOpenOrder(
            access: access,
            staff: staff,
            ownerId: owner,
            staffIds: _staffIds,
          );
          bool hand(bool locked) => canHandOver(
            access: access,
            staff: staff,
            ownerId: owner,
            staffIds: _staffIds,
            locked: locked,
          );
          final why = '${access.wire} ${staff.id} $owner';
          expect(hand(false), mayOpen, reason: why);
          expect(hand(true), isFalse, reason: why);
        }
      }
    }
    // Stichproben ausgeschrieben.
    expect(
      canHandOver(
        access: TableAccess.own,
        staff: _anna,
        ownerId: 'ben',
        staffIds: _staffIds,
        locked: false,
      ),
      isFalse,
    );
    expect(
      canHandOver(
        access: TableAccess.own,
        staff: _chef,
        ownerId: 'ben',
        staffIds: _staffIds,
        locked: true,
      ),
      isFalse,
    );
  });

  test('fromWire: unbekannt und null ergeben all', () {
    expect(TableAccess.fromWire('all'), TableAccess.all);
    expect(TableAccess.fromWire('own'), TableAccess.own);
    expect(TableAccess.fromWire(null), TableAccess.all);
    expect(TableAccess.fromWire(''), TableAccess.all);
    expect(TableAccess.fromWire('OWN'), TableAccess.all);
    expect(TableAccess.fromWire('chef'), TableAccess.all);
    expect([for (final a in TableAccess.values) a.wire], ['all', 'own']);
  });
}
