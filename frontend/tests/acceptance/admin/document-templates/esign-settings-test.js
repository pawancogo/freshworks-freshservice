import { module, test } from 'qunit';
import { visit, currentURL } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import commonUtils from 'freshservice/utils/common';
import workspace from "freshservice/utils/workspace";

const TEST_USER = {
	privileges: ['edit_service_catalog'],
	userData: {
		privileged_workspaces: { edit_service_catalog: [8, 11, 9, 12, 23] }
	}
};

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	features: ['service_catalog'],
	currentWorkspaceId: 8,
	subscription: {
		manage_subscription_url: ''
	}
};

module('Acceptance | admin | document-templates | esign-settings', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8/');

		await this.store.findAll('workspace');

		stubCurrentUser(TEST_USER);
	});


	test('Allow to visit Document Template Esign Settings page', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		await visit('/admin/document-templates/esign-settings');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/document-templates/esign-settings'), 'Document Templates Esign Settings page was visited');
	});

});
