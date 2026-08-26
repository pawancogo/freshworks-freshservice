import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import workspace from "freshservice/utils/workspace";
import commonUtils from 'freshservice/utils/common';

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
	isEsmCloudType: true,
	subscription: {
		manage_subscription_url: "/subscription"
	}
};

module('Acceptance | admin | document-templates', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8/');

		await this.store.findAll('workspace');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
	});

	hooks.afterEach(async function () {
		this.sinon.restore();
	});

	test('Allow to visit Document Templates page', async function (assert) {
		await visit('/admin/document-templates');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/document-templates'), 'Document Templates page was visited');
	});

	test('Do not allow to visit Document Templates page if user does not have privilege', async function (assert) {
		stubCurrentUser();
		this.sinon.stub(commonUtils, "openUrl");
		assert.expect(2);
		try {
			await visit('/admin/document-templates');
		} catch (e) {
			assert.equal(e.message, 'TransitionAborted');
		}
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'Redirect to admin page if user does not have privilege');
	});

	test('Do not allow to visit Document Templates page if user does not have service catalog feature', async function (assert) {
		stubCurrentAccount();
		this.sinon.stub(commonUtils, "openUrl");
		assert.expect(2);
		try {
			await visit('/admin/document-templates');
		} catch (e) {
			assert.equal(e.message, 'TransitionAborted');
		}
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'Redirect to admin page if user does not have service catalog feature');
	});

});
