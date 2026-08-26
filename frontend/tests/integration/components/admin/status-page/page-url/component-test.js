import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { set } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';


module(
	'Integration | Component | admin/status-page/page-url',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			set(this, 'store', this.owner.lookup('service:store'));
		});

		test('onDeleteStatusPageSuccess transitions to admin.status-pages.index on successful delete', async function (assert) {
			assert.expect(1);
			const sinon = getSinonContext();
			this.server.createList('status-page', 1);
			const statusPages = await this.store.findAll('status-page');
			this.model = statusPages.firstObject;

			const router = this.owner.lookup('service:router');
			const transitionToStub = sinon.stub(router, 'transitionTo');
			sinon.stub(this.model, 'destroyRecord').resolves();
			sinon.stub(this.model, 'unloadRecord');

			await render(hbs`<Admin::StatusPage::PageUrl @model={{this.model}}/>`);
			await click('[data-test-id="status-page-delete-button"]');
			await click('[data-test-id="modal-submit"]');

			assert.ok(
				transitionToStub.calledWithMatch('admin.status-pages.index'),
				'router.transitionTo is called with admin.status-pages.index after successful delete'
			);
		});

		test('Status-page delete confirmation popup', async function (assert) {
			let dangerFlashSpy = spyFlashMessage('danger');
			const statusPage = await this.store.findAll('status-page');
			this.model = statusPage.firstObject;
			await render(hbs`<Admin::StatusPage::PageUrl @model={{this.model}}/>`);

			assert.dom('[data-test-id="status-page-delete-button"]').exists();

			await click('[data-test-id="status-page-delete-button"]');

			assert.dom('[data-test-id="status-page-delete-confirmation"]').exists();

			assert.dom('[data-test-id="modal-submit"]').exists();

			await click('[data-test-id="modal-submit"]');
     
			assert.ok(
				await dangerFlashSpy.calledWithExactly(
					this.intl.t('fs.errors.something_went_wrong')
				)
			);
		});
	}
);
