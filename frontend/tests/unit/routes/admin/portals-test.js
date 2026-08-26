import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import commonUtils from 'freshservice/utils/common';

const STUB_ACCOUNT = {
	temp_features: ["mee_multiple_portals_erm"],
	currentWorkspaceId: 8
};

const STUB_USER = {
	privileges: ['admin_tasks']
};

const transition = {
	abort: () => { },
	to: {
		name: 'admin.portals'
	}
};

module('Unit | Route | admin/portals', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	let sinon;

	hooks.beforeEach(async function () {
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
		this.store = this.owner.lookup('service:store');
		this.route = this.owner.lookup('route:admin/portals');
		this.router = this.owner.lookup("service:router");
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentUser = this.owner.lookup('service:current-user');
		sinon = getSinonContext();
		const workspace = this.server.create('workspace', { id: 8, template_type: 'it' });
		this.store.pushPayload({ workspace: [workspace] });
	});

	hooks.after(function () {
		this.owner.destroy('service:router');
		this.owner.destroy('service:store');
	});

	test('beforeModel hook: Should allow the user who has "mutiple_portals" feature and "admin_tasks" privelege', async function (assert) {
		const abortSpy = sinon.stub(transition, 'abort');
		await this.route.beforeModel(transition);
		assert.ok(abortSpy.notCalled, 'Should not abort the Route');
	});

	test('beforeModel hook: Should not allow the user who does not have "mee_multiple_portals_erm" flag and redirect to legacy portals page', async function (assert) {
		this.currentAccount.temp_features = ["test"];
		const transitionToSpy = sinon.spy();
		const abortSpy = sinon.stub(transition, 'abort');
		sinon.stub(this.router, 'transitionTo').value(transitionToSpy);
		sinon.stub(commonUtils, "openUrl");
		await this.route.beforeModel(transition);
		assert.ok(abortSpy.called, 'Route is aborted');
		assert.ok(commonUtils.openUrl.calledWith('itil/portals'), 'Should redirect to legacy portals page if user does not have "mee_multiple_portals_erm" flag');
	});

	test('beforeModel hook: Should not allow the user who does not have "admin_tasks" privilege and redirect to dashboard', async function (assert) {
		this.currentUser.privileges = ["test"];
		const abortSpy = sinon.stub(transition, 'abort');
		sinon.stub(this.router, 'transitionTo');
		await this.route.beforeModel(transition);
		assert.ok(abortSpy.called, 'Route is aborted');
		assert.ok(this.router.transitionTo.calledWith('index'), 'Should redirect to dashboard page if user does not have "admin_tasks" privilege');
	});


});
