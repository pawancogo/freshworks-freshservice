import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

module('Unit | Service | permission-manager/module-change', function(hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	const USER_PRIVILEGES = [
		'create_changes',
		'edit_changes',
		'view_changes',
		'view_time_entries',
		'edit_time_entries',
		'manage_change_tasks'
	];

	const TEST_USER_WITH_ACCESS_CANT_DELETE = {
		preferences: { shortcuts_enabled: true },
		scopes: ['all_changes'],
		scoped_privileges: { 0: USER_PRIVILEGES, 1: [], 2:[], 3: [] },
		privileges: USER_PRIVILEGES,
		language: 'en',
	};

	const TEST_USER_WITHOUT_ACCESS = {
		preferences: { shortcuts_enabled: true },
		scopes: [],
		scoped_privileges: { 0: [], 1: [], 2:[], 3: [] },
		privileges: [],
		language: 'en',
	}

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.changeService = this.owner.lookup('service:permission-manager/module-change');
		const change = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate');

		this.model = await this.store.findRecord('change', change.id, { include: 'requester,stats' });
	});

	test('it exists', function(assert) {
		assert.ok(this.changeService);
	});

	test('it returns respective permissions from the permission manager when the page is new and the user has access', function(assert) {
		stubCurrentUser(TEST_USER_WITH_ACCESS_CANT_DELETE);

		const expectedPermissionHash = {
			canView: true,
			canCreate: true,
			canEdit: true,
			canDelete: false,
			scopedView: true,
			scopedCreate: true,
			scopedEdit: true,
			scopedDelete: false,
		} 
		const computedPermissions = this.changeService.computePermissions({ model: this.model, page: 'new' });
		
		assert.equal(computedPermissions.canView, expectedPermissionHash.canView, 'canView permissions are correct');
		assert.equal(computedPermissions.canCreate, expectedPermissionHash.canCreate, 'canCreate permissions are correct');
		assert.equal(computedPermissions.canEdit, expectedPermissionHash.canEdit, 'canEdit permissions are correct');
		assert.equal(computedPermissions.canDelete, expectedPermissionHash.canDelete, 'canDelete permissions are correct');
		assert.equal(computedPermissions.scopedView, expectedPermissionHash.scopedView, 'scopedView permissions are correct');
		assert.equal(computedPermissions.scopedCreate, expectedPermissionHash.scopedCreate, 'scopedCreate permissions are correct');
		assert.equal(computedPermissions.scopedEdit, expectedPermissionHash.scopedEdit, 'scopedEdit permissions are correct');
		assert.equal(computedPermissions.scopedDelete, expectedPermissionHash.scopedDelete, 'scopedDelete permissions are correct');
	});
	
	test('it returns respective permissions from the permission manager when the page is list and the user does not have any access', function(assert) {
		stubCurrentUser(TEST_USER_WITHOUT_ACCESS);

		const expectedPermissionHash = {
			canView: false,
			canCreate: false,
			canEdit: false,
			canDelete: false,
			scopedView: false,
			scopedCreate: false,
			scopedEdit: false,
			scopedDelete: false,
		} 
		const computedPermissions = this.changeService.computePermissions({ model: this.model, page: 'list' });
		
		assert.equal(computedPermissions.canView, expectedPermissionHash.canView, 'canView permissions are correct');
		assert.equal(computedPermissions.canCreate, expectedPermissionHash.canCreate, 'canCreate permissions are correct');
		assert.equal(computedPermissions.canEdit, expectedPermissionHash.canEdit, 'canEdit permissions are correct');
		assert.equal(computedPermissions.canDelete, expectedPermissionHash.canDelete, 'canDelete permissions are correct');
		assert.equal(computedPermissions.scopedView, expectedPermissionHash.scopedView, 'scopedView permissions are correct');
		assert.equal(computedPermissions.scopedCreate, expectedPermissionHash.scopedCreate, 'scopedCreate permissions are correct');
		assert.equal(computedPermissions.scopedEdit, expectedPermissionHash.scopedEdit, 'scopedEdit permissions are correct');
		assert.equal(computedPermissions.scopedDelete, expectedPermissionHash.scopedDelete, 'scopedDelete permissions are correct');
	});
});
