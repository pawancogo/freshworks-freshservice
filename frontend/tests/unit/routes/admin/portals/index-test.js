import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { t, setupIntl } from 'ember-intl/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module(
	'Unit | Route | admin/portals | index',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupIntl(hooks);

		hooks.beforeEach(async function () {
			this.route = this.owner.lookup(
				'route:admin/portals/index'
			);
			this.router = this.owner.lookup('service:router');
			this.store = this.owner.lookup('service:store');
			this.sinon = getSinonContext();
			this.route.set('router', {
				transitionTo: () => { },
				hasRoute: this.sinon.stub().returns(true),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:router');
			this.owner.destroy('service:store');
		});

		test('model hook: Should find the portal records and pass to component', async function (assert) {
			this.server.createList('portal', 20);
			const model = await this.store.query('portal', {
				page: 1,
				per_page: 30
			});
			let result = await this.route.model();

			assert.equal(result.length, model.length, 'Should return portals list');
		});

		test('model hook: Should throw error in toastr if api failed', async function (assert) {
			this.server.get('/api/_/portals', {}, 500);
			const dangerFlash = spyFlashMessage('danger');
			await this.route.model();

			assert.ok(
				dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
				'Should show something went wrong flash message as portals list api throws error'
			);
		});
	}
);
