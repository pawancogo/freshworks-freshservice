import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

const STUB_ACCOUNT = {
	id: 1,
};

const STUB_USER = {
	id: 1,
};

const transition = {
	abort: () => {},
	to: {
		name: 'admin.post-incident-reports.templates.new',
	},
};

module(
	'Unit | Route | admin/post-incident-reports/templates | new',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);

		let sinon;

		hooks.beforeEach(async function () {
			stubCurrentAccount(STUB_ACCOUNT);
			stubCurrentUser(STUB_USER);
			this.route = this.owner.lookup(
				'route:admin/post-incident-reports/templates/new'
			);
			this.router = this.owner.lookup('service:router');
			this.store = this.owner.lookup('service:store');
			this.pirTemplateService = this.owner.lookup(
				'service:post-incident-report-templates'
			);
			this.currentAccount = this.owner.lookup('service:current-account');
			this.currentUser = this.owner.lookup('service:current-user');
			this.route.set('router', {
				transitionTo: () => {},
			});
			sinon = getSinonContext();
			this.pirTemplateService.removeTitle();
		});

		hooks.after(function () {
			this.owner.destroy('service:router');
			this.owner.destroy('service:store');
		});

		test('it exists', function (assert) {
			let route = this.owner.lookup(
				'route:admin/post-incident-reports/templates/new'
			);
			assert.ok(route);
		});

		test('beforeModel hook: should abort the route as there is no template title and templateType is not set', async function (assert) {
			const abortSpy = sinon.stub(transition, 'abort');
			const transitionToSpy = sinon.spy();
			sinon.stub(this.route, 'transitionTo').value(transitionToSpy);
			this.route.pirTemplatesService = {
				templateTitle: null,
				templateType: { upload: false, create: false },
			};
			await this.route.beforeModel(transition);
			assert.ok(
				abortSpy.called,
				'Route is aborted as there is no template title'
			);
		});

		test('beforeModel hook: should allow the route if template title and template type keys are in session store', async function (assert) {
			const abortSpy = sinon.stub(transition, 'abort');
			const transitionToSpy = sinon.spy();
			this.route.router = {
				transitionTo: transitionToSpy,
				hasRoute: sinon.stub().returns(true),
			};
			this.route.pirTemplatesService = {
				templateTitle: `pirTemplateTitle::${this.currentAccount.id}::${this.currentUser.id}`,
				templateType: { upload: true, create: false },
			};
			await this.route.beforeModel(transition);
			assert.ok(
				abortSpy.notCalled,
				'Route is not aborted as session storage has template title and template type'
			);
		});

		test('model hook: should create the post incident template record and pass to component', async function (assert) {
			this.pirTemplateService.templateTitle = `Template 1`;
			await this.route.model();
			const pirTemplates = this.store.peekAll('post-incident-report-template');
			assert.equal(
				pirTemplates.firstObject?.title,
				'Template 1',
				'PIR Template model is created'
			);
		});
	}
);