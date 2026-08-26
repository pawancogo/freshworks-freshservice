import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';

const STUB_TRANSITION = {
	abort: () => {/*Do Nothing*/},
}

const ADMIN_USER = {
	privileges: ['admin_tasks']
};


module('Unit | Route | admin/msteams', function(hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			temp_features: []
		});
		stubCurrentUser(ADMIN_USER);
		this.route = this.owner.lookup('route:admin/msteams');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentUser = this.owner.lookup('service:current-user');
		this.route.set('transitionTo', () => {/*Do Nothing*/});
		this.sinon = getSinonContext();
	});

	test('it should allow users with admin privilege and account with msteams unified entry feature', async function(assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');

		//should not allow users without admin privilege'
		this.currentUser.privileges = [];
		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(abortSpy.called, 'it should abort the route');

		abortSpy.reset();
		this.currentUser.privileges = ['admin_tasks'];
		this.currentAccount.set('temp_features', []);
		await this.route.beforeModel(STUB_TRANSITION);
		assert.notOk(abortSpy.called, 'it should not abort the route');
	});

	test('it should redirect to msteams/install route when msteams not installed', async function(assert) {
		this.server.get('api/_/msteams', { installed: false});
		const transitionToStub = this.sinon.stub(this.route, 'transitionTo');
		STUB_TRANSITION['targetName'] = 'admin.msteams.install';
		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(transitionToStub.calledOnceWithExactly('admin.msteams.install'), 'it should redirect route to admin/msteams/install')
	});

	test('it should redirect to msteams/settings route when msteams installed', async function(assert) {
		this.server.get('api/_/msteams', { installed: true});
		const transitionToStub = this.sinon.stub(this.route, 'transitionTo');
		STUB_TRANSITION['targetName'] = 'admin.msteams.settings';
		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(transitionToStub.calledOnceWithExactly('admin.msteams.settings'), 'it should redirect route to admin/msteams/settings')
	});

	test('it should throw error message for 500 response', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.get('api/_/msteams', {}, 500);
		STUB_TRANSITION['targetName'] = 'admin.msteams';

		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'it should display "something went wrong" toast message');
	});

	test('MSP_ENV: Allow msteams navigation only for MSP client in MSP', async function(assert) {
		this.server.get('api/_/msteams', { installed: false});
		const fetch = this.owner.lookup('service:fetch');
		const fetchSpy = this.sinon.spy(fetch, 'request');
		const abortSpy = this.sinon.spy(STUB_TRANSITION, 'abort');

		this.currentAccount.set('currentWorkspaceId', 2);
		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(abortSpy.called, 'it should abort the route');
		this.currentAccount.set('currentWorkspaceId', 3);
		const transitionToStub = this.sinon.stub(this.route, 'transitionTo');
		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(transitionToStub.calledOnceWithExactly('admin.msteams.install'), 'it should redirect route to admin/msteams/install')
		assert.ok(fetchSpy.calledWith('msteams?workspace_id=3'), 'it should pass respective workspace id on fetch msteams');
	});
});
