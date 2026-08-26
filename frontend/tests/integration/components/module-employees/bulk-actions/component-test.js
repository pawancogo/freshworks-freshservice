import { module, test } from 'qunit';
import { click, render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { A } from "@ember/array";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

async function renderComponent(){
	await render(hbs`
		<UiComponents::AppToaster />
		<ModuleEmployees::BulkActions
			@module                = {{this.module}}
			@modelParams           = {{this.model.params}}
			@selectedRows          = {{this.selectedRows}}
			@requestType       		 = {{this.requestType}}
			@showConfirmationModal = {{this.showConfirmationModal}}
			@closeConfirmation     = {{this.hideConfirmationModal}}
			@fetchModelContent     = {{this.fetchModelContent}}
			@resetSelectionCallback= {{this.resetSelectionCallback}} />`);
}

const DEFAULT_PARAMS = {
	default_query: undefined,
	order_by: 'created_at',
	order_type: 'desc',
	page: 1,
	per_page: 30,
	query_hash: undefined,
	view: 'all',
};

module('Integration | Component | module-employees/bulk-actions', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function (assert) {
    this.store = this.owner.lookup('service:store');
    this.intl = this.owner.lookup('service:intl');

    stubCurrentUser({ preferences: { offboarding_request_ui_preference: 'compact' } });

    setProperties(this, {
			model: { params: DEFAULT_PARAMS },
			module: 'onboarding-request',
			selectedRows: A([{ id: 26 }, { id: 27 }, { id: 28 }]), // Ideally would be onboarding/offboarding-request models
			requestType: 'close',
			showConfirmationModal: true,
			hideConfirmationModal: () => {
				assert.ok(true, 'Hide confirmation modal is called');
			},
			fetchModelContent: {
				perform: () => {
				assert.ok(true, 'Refresh model is called');
				}
			},
			resetSelectionCallback: () => {
			assert.ok(true, 'Reset selection is called after bulk action');
			}
		});
	});

	test('Bulk action confirmation model assertions and interactions', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");

		await renderComponent();
		assert.dom('.ember-modal-dialog').isVisible('Confirmation model is visible');
		assert.dom('#modal-title').hasText(this.intl.t('fs.common.attention'));
		assert.dom('[data-test-id="ui-modal-body"]').hasText(this.intl.t('fs.employee_journeys.cancel_closure_confirmation'));
		assert.dom('[data-test-id="modal-cancel"]').hasText(this.intl.t('fs.common.cancel'));
		assert.dom('[data-test-id="modal-submit"]').hasText(this.intl.t('fs.common.proceed'));

		await click('[data-test-id="modal-submit"]');
		assert.ok(
			successToastrSpy.calledOnceWithExactly(this.intl.t('fs.employee_journeys.request_status_update'))
		);
	});

	test('Bulk action failure scenario with failed request modal', async function(assert) {
		this.server.isPartialSuccess = true;
		await renderComponent();
		await click('[data-test-id="modal-submit"]');
		await waitFor('.toaster__message');
		assert.dom('.toaster__message .hyperlink-btn').hasText(this.intl.t('fs.employee_journeys.failed_count', { count: 3 }));
		assert.dom('.toaster__message').containsText(this.intl.t('fs.employee_journeys.close_request_error_msg'));
		await click('.toaster__message .hyperlink-btn');
		assert.dom('[data-test-id="bulk-request-failure-wrapper"]').isVisible('Failed request modal is visible');
		assert.dom('[data-test-id="error-wrapper"]').exists({ count: 1 }, 'One error type of failure is displayed');
		assert.dom('[data-test-id="error-wrapper"] .failure-title').hasText(this.intl.t('fs.employee_journeys.invalid_status_change'));
		assert.dom('[data-test-id="error-wrapper"] .failure-info').hasText('The following requests could not be closed because they are in Awaiting Information status');
		assert.dom('[data-test-id="error-wrapper"] [data-test-id="failed-request"]').exists({ count: 3 }, 'Three failed requests are displayed');
		this.server.isPartialSuccess = false;
	});

	test('Bulk action failure scenario with failed request modal for cancel request type', async function(assert) {
		this.server.isPartialSuccess = true;
		this.set('requestType', 'cancel');
		await renderComponent();
		await click('[data-test-id="modal-submit"]');
		await waitFor('.toaster__message');
		assert.dom('.toaster__message .hyperlink-btn').hasText(this.intl.t('fs.employee_journeys.failed_count', { count: 3 }));
		assert.dom('.toaster__message').containsText(this.intl.t('fs.employee_journeys.cancel_request_error_msg'));
		await click('.toaster__message .hyperlink-btn');
		assert.dom('[data-test-id="bulk-request-failure-wrapper"]').isVisible('Failed request modal is visible');
		assert.dom('[data-test-id="error-wrapper"]').exists({ count: 1 }, 'One error type of failure is displayed');
		assert.dom('[data-test-id="error-wrapper"] .failure-title').hasText(this.intl.t('fs.employee_journeys.invalid_status_change'));
		assert.dom('[data-test-id="error-wrapper"] .failure-info').hasText('The following requests could not be closed because they are in Awaiting Information status');
		assert.dom('[data-test-id="error-wrapper"] [data-test-id="failed-request"]').exists({ count: 3 }, 'Three failed requests are displayed');
		this.server.isPartialSuccess = false;
	});

	test('Bulk action failure scenario api failure', async function(assert) {
		this.server.isError = true;
		let errorToastrSpy = spyFlashMessage("danger");
		await renderComponent();

		await click('[data-test-id="modal-submit"]');
		assert.ok(
			errorToastrSpy.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
		this.server.isError = false;

		this.server.isAccessDenied = true;
		await click('[data-test-id="modal-submit"]');
		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
		this.server.isAccessDenied = false;

		this.server.isUnprocessable = true;
		await click('[data-test-id="modal-submit"]');
		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
		this.server.isUnprocessable = false;
	});

	test('Bulk action failure scenario api failure - Offboarding', async function(assert) {
		setProperties(this, {
			module: 'offboarding-request'
		});

		this.server.isError = true;
		let errorToastrSpy = spyFlashMessage("danger");
		await renderComponent();

		await click('[data-test-id="modal-submit"]');
		assert.ok(
			errorToastrSpy.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
		this.server.isError = false;

		this.server.isAccessDenied = true;
		await click('[data-test-id="modal-submit"]');
		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
		this.server.isAccessDenied = false;

		this.server.isUnprocessable = true;
		await click('[data-test-id="modal-submit"]');
		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
		this.server.isUnprocessable = false;
	});
})
