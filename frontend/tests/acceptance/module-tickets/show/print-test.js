import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import commonUtils from 'freshservice/utils/common';

const TEST_USER = {
	preferences: { ticket_ui_preference: 'table' },
	scopes: ['all_tickets'],
	privileges: ['manage_tickets', 'edit_ticket_properties', 'merge_or_split_ticket', 'reply_ticket', 'delete_ticket'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};

const TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
};

module('Acceptance | module-tickets/show/print', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	let printStub;

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();

		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agentsGroups');
		this.server.loadFixtures('tickets');
		await this.store.findAll('workspace');
		printStub = this.sinon.stub(window, 'print');

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.afterEach(function () {
		printStub.restore();
	});

	test('Allow to visit ticket print page', async function (assert) {
		await visit('/tickets/12/print');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/tickets/12/print'), 'Print page is visited');
	});

	test('Do not allow to visit ticket print page if the ticket was in deleted state', async function (assert) {
		this.sinon.stub(commonUtils, "openUrl");
		assert.expect(2);
		try {
			await visit('/tickets/21/print');
		} catch (e) {
			assert.equal(e.message, 'TransitionAborted');
		}
		assert.ok(commonUtils.openUrl.calledWith('a/tickets', 21), 'Redirect to show page if user does not have privilege');

		this.sinon.restore();
	});

});
