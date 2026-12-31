@Tags(['database'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/security/password_hasher.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/authentication/data/auth_repository_impl.dart';
import 'package:zaymax/features/authentication/domain/entities/session_entities.dart';
import 'package:zaymax/features/authentication/domain/repositories/auth_repository.dart';
import 'package:zaymax/features/shifts/data/shift_repository_impl.dart';
import 'package:zaymax/features/shifts/domain/entities/shift_entities.dart';

void main() {
  late AppDatabase database;
  late ShiftRepositoryImpl repository;
  late String userId;
  late String organizationId;
  late String branchId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    final auth = AuthRepositoryImpl(database, PasswordHasher());
    final result = await auth.registerOwner(
      const OwnerRegistration(
        displayName: 'Shop Owner',
        username: 'owner',
        password: 'owner-password',
        recoveryCode: 'owner-recovery-code',
        businessName: 'Test Shop',
        branchName: 'Main',
      ),
    );
    userId = (result as Success<AppUser>).value.id;
    organizationId = (await auth.businessesFor(userId)).single.id;
    branchId = (await auth.mainBranch(organizationId))!.id;
    repository = ShiftRepositoryImpl(database, PasswordHasher());
  });

  tearDown(() => database.close());

  test('opening, drawer operations, and close persist accurate totals',
      () async {
    final opened = await repository.openShift(
      organizationId: organizationId,
      branchId: branchId,
      userId: userId,
      deviceId: 'device-1',
      openingFloatMinor: 10000,
    );
    expect(opened, isA<Success<ShiftSummary>>());
    final shift = (opened as Success<ShiftSummary>).value;

    expect(
      await repository.recordDrawerOperation(
        organizationId: organizationId,
        userId: userId,
        deviceId: 'device-1',
        shiftId: shift.id,
        type: DrawerOperationType.payIn,
        amountMinor: 1000,
      ),
      isA<Success<void>>(),
    );
    expect(
      await repository.recordDrawerOperation(
        organizationId: organizationId,
        userId: userId,
        deviceId: 'device-1',
        shiftId: shift.id,
        type: DrawerOperationType.payOut,
        amountMinor: 250,
        note: 'Petty cash purchase',
      ),
      isA<Success<void>>(),
    );

    final breakdown = await repository.breakdown(
      organizationId: organizationId,
      shiftId: shift.id,
    );
    expect(breakdown.openingFloatMinor, 10000);
    expect(breakdown.payInsMinor, 1000);
    expect(breakdown.payOutsMinor, 250);
    expect(breakdown.expectedCashMinor, 10750);

    final closed = await repository.closeShift(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      shiftId: shift.id,
      countedCashMinor: 10700,
      notes: 'Counted variance confirmed.',
    );
    expect(closed, isA<Success<ShiftSummary>>());
    final summary = (closed as Success<ShiftSummary>).value;
    expect(summary.status, ShiftStatus.closed);
    expect(summary.expectedCashMinor, 10750);
    expect(summary.countedCashMinor, 10700);
    expect(summary.varianceMinor, -50);

    final actions = (await database.select(database.auditEvents).get())
        .map((event) => event.action)
        .toSet();
    expect(
      actions,
      containsAll({'SHIFT_OPEN', 'DRAWER_PAY_IN', 'DRAWER_PAY_OUT'}),
    );
  });
}
