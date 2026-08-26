import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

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
	currentWorkspaceId: 8
};

const uniq = function () {
  let uniqList = [];

  for (let i = 0; i < this.length; i++) {
    if (uniqList.indexOf(this[i]) === -1) {
      uniqList.push(this[i]);
    }
  }

  return uniqList;
};

module('Acceptance | admin | document-templates | new', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8/');

		await this.store.findAll('workspace');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		Array.prototype.uniq = uniq;
	});


	test('Allow to visit Document Template create page', async function (assert) {
		await visit('/admin/document-templates/new');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/document-templates/new'), 'Document Templates create page was visited');
	});

	test('Do not allow to visit Document Template new page when service catalog feature is absent', async function (assert) {
		assert.expect(2);
		const accountWithoutFeature = { ...TEST_ACCOUNT, features: [] };
		stubCurrentAccount(accountWithoutFeature);
		this.sinon.stub(commonUtils, "openUrl");
		try {
			await visit('/admin/document-templates/new');
		} catch (e) {
			assert.equal(e.message, 'TransitionAborted');
		}
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'Redirect to admin page if user is does not have access');

		this.sinon.restore();
	});

});
