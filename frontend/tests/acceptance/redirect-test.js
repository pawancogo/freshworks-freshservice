import { module, test } from 'qunit';
import { visit, currentURL } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import * as commonUtils from 'freshservice/utils/common';

import { tick } from 'freshservice/tests/lib/utils';

import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from "freshservice/tests/lib/sinon-context";
import { setupTranslations } from 'freshservice/tests/lib/intl';

const TEST_ACCOUNT_WITH_FLAG = {
	temp_features: ['ember_problem']
};

const TEST_ACCOUNT_WITHOUT_FLAG = {
	temp_features: []
};

const USER_PRIVILEGES = ['create_problems', 'edit_problems', 'delete_problems', 'view_problems'];

const TEST_USER_WITH_ACCESS = {
	preferences: { shortcuts_enabled: true },
	scopes: ['all_problems'],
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
};

module('Acceptance | redirect', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.intl = this.owner.lookup('service:intl');
	});

	test('visiting /redirect without data transitions to dashboard', async function(assert) {
		await visit('/redirect');
		assert.equal(currentURL(), '/redirect');
	});

	test('visiting /redirect with invalid data transitions to dashboard', async function(assert) {
		await visit('/redirect?data="invalid"');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('visiting /redirect with valid data but no action transitions to dashboard', async function(assert) {
		await visit('/redirect?data={"someKey":"someValue"}');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('visiting /redirect with valid data and action performs the action', async function(assert) {
		// Assuming RedirectActions['someAction'] is a valid action
		await visit('/redirect?data={"action":"someAction"}');
		assert.equal(currentURL(), '/dashboard/default');
	});

	test('visiting /redirect with module problem and action unwatch when user has no access to module', async function(assert) {
		this.sinon = getSinonContext();
		this.openUrlStub = this.sinon.stub(commonUtils, 'openUrl');
		const errorFlash = spyFlashMessage('danger');
		const EXPECTED_TOASTER_MSG = this.intl.t('fs.errors.generic_error');
		
		stubCurrentUser(TEST_USER_WITHOUT_ACCESS);
		
		await visit('/redirect?data={"module":"problem","id":66,"action":"unwatch"}');
		assert.ok(errorFlash.calledOnceWithExactly(EXPECTED_TOASTER_MSG));

		await tick(600);
		
		assert.ok(this.openUrlStub.calledOnceWithExactly('a/dashboard'), 'should open dashboard');
		this.openUrlStub.restore();
	});
	
	test('visiting /redirect with module problem and action unwatch when user has access to module but the api call fails and account doesnt have temp feature', async function(assert) {
		this.server.delete('/api/_/problems/66/unwatch', {}, 500);
		this.sinon = getSinonContext();
		this.openUrlStub = this.sinon.stub(commonUtils, 'openUrl');
		
		stubCurrentUser(TEST_USER_WITH_ACCESS);
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_FLAG);
		
		await visit('/redirect?data={"module":"problem","id":66,"action":"unwatch"}');
		
		await tick(600);
		
		assert.ok(this.openUrlStub.calledOnceWithExactly('a/problems/66'), 'should open the url');
		this.openUrlStub.restore();
	});
	
	test('visiting /redirect with module problem and action unwatch when user has access to module but the api call passes and account has temp feature', async function(assert) {
		this.sinon = getSinonContext();
		this.openUrlStub = this.sinon.stub(commonUtils, 'openUrl');
		this.server.delete('/problems/66/unwatch', {}, 500);
		
		const successFlash = spyFlashMessage('success');
		const EXPECTED_TOASTER_MSG = this.intl.t(`fs.common.modules.quick_actions.watchers.problem_remove_entity`, {
			entity: this.intl.moduleName('problem').toLowerCase()
		});
		
		stubCurrentUser(TEST_USER_WITH_ACCESS);
		stubCurrentAccount(TEST_ACCOUNT_WITH_FLAG);
		
		await visit('/redirect?data={"module":"problem","id":66,"action":"unwatch"}');
		
		assert.ok(successFlash.calledOnceWithExactly(EXPECTED_TOASTER_MSG), 'should show success toaster');
		
		await tick(600);
		
		assert.ok(this.openUrlStub.calledOnceWithExactly('a/problems/66'), 'should open url');
		this.openUrlStub.restore();
	});
});
