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
	'Unit | Route | admin/post-incident-reports/templates | edit',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.route = this.owner.lookup(
				'route:admin/post-incident-reports/templates/edit'
			);
			this.router = this.owner.lookup('service:router');
			this.store = this.owner.lookup('service:store');
			this.sinon = getSinonContext();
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

		test('model hook: should find the post incident template record and pass to component', async function (assert) {
			const pirTemplate = this.server.create('post-incident-report-template');
			const model = await this.store.findRecord(
				'post-incident-report-template',
				pirTemplate.id
			);
			let result = await this.route.model({ id: model.id });

			assert.equal(result.id, pirTemplate.id, 'pirTemplate is returned');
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
				'Transitioned to admin.post-incident-reports.manage.templates'
			);
		});
	}
);