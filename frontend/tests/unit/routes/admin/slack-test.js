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

const RESPONSE_MOCK =  {
	"installed": true
}



module('Unit | Route | admin/slack', function(hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			temp_features: []
		});
		stubCurrentUser(ADMIN_USER);
		this.route = this.owner.lookup('route:admin/slack');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentUser = this.owner.lookup('service:current-user');
		this.route.set('transitionTo', () => {/*Do Nothing*/});
		this.sinon = getSinonContext();
    this.fetchMock = {
      request: this.sinon.stub()
    };
	});

	test('it should allow users with admin privilege and account with servicebot slack onboarding feature', async function(assert) {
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

  test('model should return expected API response and make transitions appropriately', async function(assert) {
    this.server.get('api/_/slack', { installed: true});
    this.route.transitionTo = this.sinon.stub();

    let result = await this.route.model();

    assert.deepEqual(result, RESPONSE_MOCK, 'Model should return the correct response'); 
    assert.ok(this.route.transitionTo.calledWith('admin.slack.settings'), 'Transitioned to the correct route');
  });

	test('it should redirect to slack/install route when slack not installed', async function(assert) {
		this.server.get('api/_/slack', { installed: false});
		const transitionToStub = this.sinon.stub(this.route, 'transitionTo');
		STUB_TRANSITION['targetName'] = 'admin.slack.install';
		await this.route.model(STUB_TRANSITION);
		assert.ok(transitionToStub.calledOnceWithExactly('admin.slack.install'), 'it should redirect route to admin/slack/install')
	});

	test('it should redirect to slack/settings route when slack installed', async function(assert) {
		this.server.get('api/_/slack', { installed: true});
		const transitionToStub = this.sinon.stub(this.route, 'transitionTo');
		STUB_TRANSITION['targetName'] = 'admin.slack.settings';
		await this.route.model(STUB_TRANSITION);
		assert.ok(transitionToStub.calledOnceWithExactly('admin.slack.settings'), 'it should redirect route to admin/slack/settings')
	});

	test('it should throw error message for 500 response', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.get('api/_/slack', {}, 500);
		STUB_TRANSITION['targetName'] = 'admin.slack';

		await this.route.model(STUB_TRANSITION);
		assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'it should display "something went wrong" toast message');	
	});

	test('MSP_ENV: Allow slack navigation only for MSP client in MSP', async function(assert) {
		this.server.get('api/_/slack', { installed: false});
		const fetch = this.owner.lookup('service:fetch');
		const fetchSpy = this.sinon.spy(fetch, 'request');
		const abortSpy = this.sinon.spy(STUB_TRANSITION, 'abort');

		this.currentAccount.set('currentWorkspaceId', 2);
		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(abortSpy.called, 'it should abort the route');
		this.currentAccount.set('currentWorkspaceId', 3);
		await this.route.beforeModel(STUB_TRANSITION);
		const transitionToStub = this.sinon.stub(this.route, 'transitionTo');
		await this.route.model();
		assert.ok(transitionToStub.calledOnceWithExactly('admin.slack.install'), 'it should redirect route to admin/slack/install')
		assert.ok(fetchSpy.calledWith('slack?workspace_id=3'), 'it should pass respective workspace id on fetch slack');
	});
});
