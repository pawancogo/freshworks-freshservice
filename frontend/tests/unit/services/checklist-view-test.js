import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { CHECKLIST_STATUS } from 'freshservice/constants/service-requests/common';

module('Unit | Service | checklist-view', function (hooks) {
	setupTest(hooks);

	test('it exists with correct defaults', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		assert.ok(service);
		assert.strictEqual(service.expandReqItemId, null);
		assert.strictEqual(service.refreshTrigger, 0);
		assert.strictEqual(service.validationErrorSrId, null);
		assert.strictEqual(service.expandTrigger, 0);
		assert.strictEqual(service._pendingCount, 0);
	});

	test('requestViewChecklist sets expandReqItemId and increments expandTrigger', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.requestViewChecklist(42);
		assert.strictEqual(service.expandReqItemId, 42);
		assert.strictEqual(service.expandTrigger, 1);

		service.requestViewChecklist(42);
		assert.strictEqual(service.expandTrigger, 2, 'increments even for same id');
	});

	test('clearExpandReqItemId resets expandReqItemId', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.requestViewChecklist(10);
		service.clearExpandReqItemId();
		assert.strictEqual(service.expandReqItemId, null);
	});

	test('setPendingCount stores pending count', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setPendingCount(2);
		assert.strictEqual(service._pendingCount, 2);
	});

	test('itemResolved decrements pending count and bumps refreshTrigger at zero', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setPendingCount(3);

		service.itemResolved();
		assert.strictEqual(service._pendingCount, 2);
		assert.strictEqual(service.refreshTrigger, 0, 'not triggered yet');

		service.itemResolved();
		assert.strictEqual(service._pendingCount, 1);
		assert.strictEqual(service.refreshTrigger, 0, 'still not triggered');

		service.itemResolved();
		assert.strictEqual(service._pendingCount, 0);
		assert.strictEqual(service.refreshTrigger, 1, 'triggered when all resolved');
	});

	test('itemResolved does not go below zero', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.itemResolved();
		assert.strictEqual(service._pendingCount, 0);
		assert.strictEqual(service.refreshTrigger, 1, 'triggers when already at 0');
	});

	test('hasMandatoryUnchecked returns false for null/empty data', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		assert.false(service.hasMandatoryUnchecked(null));
		assert.false(service.hasMandatoryUnchecked({}));
		assert.false(service.hasMandatoryUnchecked({ items: [] }));
	});

	test('hasMandatoryUnchecked returns true when mandatory item is unchecked', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		const data = {
			items: [
				{ mandatory: true, checked: true },
				{ mandatory: true, checked: false },
				{ mandatory: false, checked: false },
			],
		};
		assert.true(service.hasMandatoryUnchecked(data));
	});

	test('hasMandatoryUnchecked returns false when all mandatory items are checked', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		const data = {
			items: [
				{ mandatory: true, checked: true },
				{ mandatory: false, checked: false },
			],
		};
		assert.false(service.hasMandatoryUnchecked(data));
	});

	test('setValidationError sets srId and bumps expandTrigger', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setValidationError(55);
		assert.strictEqual(service.validationErrorSrId, 55);
		assert.strictEqual(service.expandTrigger, 1);
	});

	test('setValidationError with null clears validationErrorSrId', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setValidationError(10);
		service.setValidationError(null);
		assert.strictEqual(service.validationErrorSrId, null);
	});

	test('clearValidationError resets validationErrorSrId', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setValidationError(10);
		service.clearValidationError();
		assert.strictEqual(service.validationErrorSrId, null);
	});

	test('resetPendingState clears all state', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setPendingCount(5);
		service.setValidationError(99);
		service.setSrDisabled(10, true);

		service.resetPendingState();

		assert.strictEqual(service._pendingCount, 0);
		assert.strictEqual(service.validationErrorSrId, null);
		assert.strictEqual(service.expandTrigger, 0);
		assert.strictEqual(service._srDisabledMap.size, 0, '_srDisabledMap is cleared');
	});

	test('setSrDisabled stores value and bumps refreshTrigger when value changes', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setSrDisabled(42, true);
		assert.true(service.getSrDisabled(42));
		assert.strictEqual(service.refreshTrigger, 1);

		service.setSrDisabled(42, false);
		assert.false(service.getSrDisabled(42));
		assert.strictEqual(service.refreshTrigger, 2);
	});

	test('setSrDisabled with checklistId invalidates only that cache entry', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service._checklistCache.set(10, { id: 10, frozen: false });
		service._checklistCache.set(20, { id: 20, frozen: false });
		service.setSrDisabled(1, true, 10);
		assert.strictEqual(service.refreshTrigger, 1);
		assert.false(service._checklistCache.has(10), 'checklist 10 dropped');
		assert.true(service._checklistCache.has(20), 'checklist 20 kept');
	});

	test('setSrDisabled does not bump refreshTrigger when value is unchanged', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setSrDisabled(10, true);
		assert.strictEqual(service.refreshTrigger, 1);

		service.setSrDisabled(10, true);
		assert.strictEqual(service.refreshTrigger, 1, 'refreshTrigger unchanged when value same');
	});

	test('getSrDisabled returns null when not set', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		assert.strictEqual(service.getSrDisabled(99), null);
		assert.strictEqual(service.getSrDisabled(null), null);
	});

	test('getSrDisabled returns value when set', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setSrDisabled(5, true);
		service.setSrDisabled(6, false);
		assert.true(service.getSrDisabled(5));
		assert.false(service.getSrDisabled(6));
	});

	test('itemResolved bumps refreshTrigger when pending reaches zero', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setPendingCount(1);
		service.itemResolved();
		assert.strictEqual(service._pendingCount, 0);
		assert.strictEqual(service.refreshTrigger, 1);
	});

	test('requestedItemDeleted bumps refresh and drops checklist cache', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service._checklistCache.set(77, { id: 77 });
		service.setPendingCount(0);
		const prev = service.refreshTrigger;

		service.requestedItemDeleted({ checklistId: 77, checklistStatus: CHECKLIST_STATUS.CHECKLIST_MATCHED, srId: 9 });

		assert.false(service._checklistCache.has(77));
		assert.strictEqual(service.refreshTrigger, prev + 1);
		assert.strictEqual(service._pendingCount, 0);
	});

	test('requestedItemDeleted decrements pending count when deleted row was PENDING', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setPendingCount(2);
		service.requestedItemDeleted({ checklistStatus: CHECKLIST_STATUS.PENDING, srId: 1 });
		assert.strictEqual(service._pendingCount, 1);
	});

	test('requestedItemDeleted clears validation and expand when they target the deleted sr', function (assert) {
		const service = this.owner.lookup('service:checklist-view');
		service.setValidationError(5);
		service.requestViewChecklist(5);
		service.requestedItemDeleted({ srId: 5 });
		assert.strictEqual(service.validationErrorSrId, null);
		assert.strictEqual(service.expandReqItemId, null);
	});
});
