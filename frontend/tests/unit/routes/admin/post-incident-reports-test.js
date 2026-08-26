import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { t } from 'ember-intl/test-support';

const STUB_ACCOUNT = {
	features: ['major_incident'],
	currentWorkspaceId: 8,
};

const STUB_USER = {
	privileges: ['manage_pir_templates'],
};

const transition = {
	abort: () => {},
	to: {
		name: 'admin.post-incident-reports',
	},
};

module('Unit | Route | admin/post-incident-reports', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	let sinon;
	hooks.beforeEach(async function () {
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
		this.sandbox = getSinonContext();
		this.store = this.owner.lookup('service:store');
		this.route = this.owner.lookup('route:admin/post-incident-reports');
		this.router = this.owner.lookup('service:router');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.route.set('router', {
			transitionTo: () => {},
			hasRoute: () => true,
		});
		sinon = getSinonContext();
		const workspace = this.server.create('workspace', {
			id: 8,
			template_type: 'it',
		});
		this.store.pushPayload({ workspace: [workspace] });
	});

	hooks.after(function () {
		this.owner.destroy('service:router');
		this.owner.destroy('service:store');
	});

	test('it exists', function (assert) {
		let route = this.owner.lookup('route:admin/post-incident-reports');
		assert.ok(route);
	});

	test('should allow the user who has "manage_pir_templates" privelege', async function (assert) {
		const abortSpy = sinon.stub(transition, 'abort');
		await this.route.beforeModel(transition);
		assert.ok(abortSpy.notCalled, 'Route is not aborted');
	});

	test('should block user without correct privileges', async function (assert) {
		const nonITWorkspace = this.server.create('workspace', {
			id: 8,
			template_type: 'hr',
		});
		this.store.pushPayload({ workspace: [nonITWorkspace] });
		const abortSpy = sinon.stub(transition, 'abort');
		const dangerFlash = spyFlashMessage('danger');
		await this.route.beforeModel(transition);
		assert.ok(abortSpy.calledOnce, 'Route is abort called');
		assert.ok(
			dangerFlash.calledWith(t('fs.errors.not_allowed')),
			'Used not allowed'
		);
	});
});
