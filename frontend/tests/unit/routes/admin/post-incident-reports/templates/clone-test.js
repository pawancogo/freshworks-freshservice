import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import workspace from 'freshservice/utils/workspace';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module(
	'Unit | Route | admin/post-incident-reports/templates | clone',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.route = this.owner.lookup(
				'route:admin/post-incident-reports/templates/clone'
			);
			this.router = this.owner.lookup('service:router');
			this.store = this.owner.lookup('service:store');
			this.sinon = getSinonContext();
			await this.store.findAll('workspace');
			this.workspace = this.server.create('workspace', { id: 8 });
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
			this.route.set('router', {
				transitionTo: () => {},
				hasRoute: this.sinon.stub().returns(true),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:router');
			this.owner.destroy('service:store');
		});

		test('it exists', function (assert) {
			assert.ok(this.route);
		});

		test('model hook: should clone the post incident template record and pass to component', async function (assert) {
			const pirTemplate = this.server.create('post-incident-report-template', {
				workspaceId: this.workspace.id,
			});
			const model = await this.store.findRecord(
				'post-incident-report-template',
				pirTemplate.id
			);

			let result = await this.route.model({ id: model.id });

			assert.notEqual(
				result.id,
				pirTemplate.id,
				'cloned pirTemplate is not same as original pirTemplate'
			);

			assert.equal(
				result.title,
				`${pirTemplate.title} (${this.intl.t('fs.common.copy')} 1)`,
				'cloned pirTemplate has copied title'
			);
		});

		test('model hook: should generate title with new copy count if the template is already a clone', async function (assert) {
			const copyText = 'Copy';
			// Stubbing the translation for copy since regex match fails due to () in the intl string
			this.sinon
				.stub(this.intl, 't')
				.withArgs('fs.common.copy')
				.returns(copyText);
			const pirTemplate = this.server.create('post-incident-report-template', {
				title: `Test Template (${copyText} 1)`,
				workspaceId: this.workspace.id,
			});
			const model = await this.store.findRecord(
				'post-incident-report-template',
				pirTemplate.id
			);

			let result = await this.route.model({ id: model.id });

			assert.notEqual(
				result.id,
				pirTemplate.id,
				'cloned pirTemplate is not same as original pirTemplate'
			);

			assert.equal(
				result.title,
				`Test Template (${copyText} 2)`,
				'cloned pirTemplate has copied title'
			);
		});

		test('model hook: should redirect to admin.post-incident-reports if record not found', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			const transitionToSpy = this.sinon.spy();
			this.sinon.stub(this.route, 'transitionTo').value(transitionToSpy);
			await this.route.model({ id: 1 });

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.not_allowed')),
				'shows not allowed flash message'
			);
			assert.ok(
				transitionToSpy.calledWith(
					'admin.post-incident-reports.manage.templates'
				),
				'transitioned to admin.post-incident-reports.manage.templates'
			);
		});
	}
);