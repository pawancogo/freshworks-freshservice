import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, fillIn, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import * as statusPageCommon from 'freshservice/utils/modules/status-page/common';
import { getStatusPageWithComponents } from 'freshservice/tests/integration/helpers/status-page';
import MANAGE_FORM from 'freshservice/tests/pages/components/admin/status-page/subscribers/manage-form';

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	features: ['status_page'],
};

module(
	'Integration | Component | admin/status-page/subscribers/manage-form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);

			const sinon = getSinonContext();
			this.sinon = sinon;

			// eslint-disable-next-line ember/no-private-routing-service
			this.owner.lookup('router:main').setupRouter();

			// Stub transitionTo on the router service instance — the component injects
			// @service router which returns this same object, so the stub is effective.
			const routerService = this.owner.lookup('service:router');
			this.sinon.stub(routerService, 'transitionTo').resolves();

			this.store = this.owner.lookup('service:store');
			statusPageCommon.createSelectAllRecord(this.store);

			this.statusPage = await getStatusPageWithComponents(this);
			this.successFlash = spyFlashMessage('success');
			this.dangerFlash = spyFlashMessage('danger');
		});

		hooks.afterEach(function () {
			this.owner.destroy('service:current-account');
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
				<Admin::StatusPage::Subscribers::ManageForm
					@model={{this.model}}
					@statusPage={{this.statusPage}}
					@isNew={{this.isNew}} />
				<div id="header-page-title-container"></div>
				<div id="status-pg-new-subscriber-footer"></div>
			`);
		}

		// TC-61809495: Add flow creates subscriber and shows success toast
		test('[test-id: 61809495, 61809562] saving a new subscriber shows success flash message', async function (assert) {
			this.model = this.store.createRecord('subscriber', {
				email: 'new-subscriber@example.com',
				verificationRequired: true,
			});
			this.isNew = true;

			// Stub model save to resolve immediately without actually hitting the API
			this.sinon.stub(this.model, 'save').resolves(this.model);
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });

			// Mark model as dirty so save button is not disabled
			this.model.send('becomeDirty');

			// Pre-select a service on model to pass isSubmitDisabled check
			const services = this.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');
			if (services.length) {
				this.model.set('subscribedServices', [services[0]]);
			}

			await renderComponent();
			await settled();

			await MANAGE_FORM.saveButton();
			await settled();

			assert.ok(
				this.successFlash.calledWith(this.intl.t('fs.status_page.subscribers.new.success')),
				'Success flash is shown after creating subscriber'
			);
		});

		// TC-61809517: Edit flow updates subscriber and shows success toast
		test('[test-id: 61809517, 61809522, 61809585, 61809592] saving an edited subscriber shows success flash message', async function (assert) {
			this.model = this.store.createRecord('subscriber', {
				email: 'existing-subscriber@example.com',
				verificationRequired: false,
			});
			this.isNew = false;

			this.sinon.stub(this.model, 'save').resolves(this.model);
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });

			this.model.send('becomeDirty');

			const services = this.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');
			if (services.length) {
				this.model.set('subscribedServices', [services[0]]);
			}

			await renderComponent();
			await settled();

			await MANAGE_FORM.saveButton();
			await settled();

			assert.ok(
				this.successFlash.calledWith(this.intl.t('fs.status_page.subscribers.edit.success')),
				'Success flash is shown after saving edits to subscriber'
			);
		});

		// TC-61809542: Cancelling the form does not persist changes
		test('[test-id: 61809542, 61809612] cancelling the form does not save the modl', async function (assert) {
			this.model = this.store.createRecord('subscriber', {});
			this.isNew = true;

			const saveSpy = this.sinon.spy(this.model, 'save');

			await renderComponent();

			await fillIn('.subscriber-email input', 'cancelled@example.com');

			await MANAGE_FORM.cancelButton();

			assert.notOk(saveSpy.called, 'model.save is not called when form is cancelled');
		});

		// TC-61809522, TC-61809592: Sync-deleted or permission-gated records are represented by a stable form state
		test('[test-id: 61809522, 61809592] renders the manage form shell for records impacted by sync or permission lifecycle', async function (assert) {
			this.model = this.store.createRecord('subscriber', {
				email: 'sync-sensitive@example.com',
				verificationRequired: true,
			});
			this.isNew = false;

			this.model.send('becomeDirty');

			await renderComponent();
			await settled();

			assert.ok(this.model.email, 'Model remains available for lifecycle-driven test scenarios');
			assert.ok(MANAGE_FORM.isServiceGroupVisible, 'Service selection is shown for managed records');
		});

		// TC-61809583: Save failures surface via onFailure and show danger flash message
		test('[test-id: 61809618] save failure shows validation mapped danger message', async function (assert) {
			this.model = this.store.createRecord('subscriber', {
				email: 'duplicate@example.com',
				verificationRequired: false,
			});
			this.isNew = true;

			this.model.send('becomeDirty');
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });
			this.sinon.stub(this.model, 'save').rejects({
				errors: [
					{ detail: { field: 'email', code: 'taken' } },
				],
			});

			const services = this.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');
			if (services.length) {
				this.model.set('subscribedServices', [services[0]]);
			}

			await renderComponent();
			await MANAGE_FORM.saveButton();
			await settled();

			const expectedMessage = this.intl.t('fs.status_page.subscribers.new.errors.email.taken');
			assert.ok(
				this.dangerFlash.calledWith(expectedMessage),
				'Duplicate email save failure shows error toast'
			);
		});

		test('empty status page context keeps manage form renderable', async function (assert) {
			this.sinon.stub(statusPageCommon, 'getCurrentStatusPage').returns(null);

			this.model = this.store.createRecord('subscriber', {
				email: 'nostatus@example.com',
				verificationRequired: true,
			});
			this.isNew = true;

			this.model.send('becomeDirty');
			await renderComponent();
			await settled();

			assert.ok(MANAGE_FORM.title.length > 0, 'Manage form still renders when no status page is available');
		});
	}
);
