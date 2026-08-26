import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { click, render, settled, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { A } from '@ember/array';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import moment from 'moment';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	getStatusIncidentData,
} from 'freshservice/tests/integration/helpers/status-page/incident';
import {
	selectTime,
} from 'freshservice/tests/integration/helpers/status-page';
import statusIncidentResolveForm from 'freshservice/tests/pages/components/app-components/status-page/incident/resolve';

module('Integration | Component | app-components/status-page/incident/resolve', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	async function renderComponent() {
		await render(hbs`
			<AppComponents::StatusPage::Incident::Resolve
				@statusIncident={{this.statusIncident}}
				@source = {{this.ticket}}
				@statusPage ={{this.statusPage}}
				@hideResolveConfirmation={{this.hideResolveConfirmation}}
				@closeModal={{this.closeModal}}
			/>
	`);
	}

	hooks.beforeEach(async function () {

		const { statusIncident, statusPage, ticket } = await getStatusIncidentData(this, false);
		const sinon = getSinonContext();
		const mockCurrentAccount = {
			accountDateFormat: 'DD MMM, YYYY',
			isSingleWsMode: false,
			currentWorkspaceId: 1
		}
		const mockCurrentUser = {
			userTimeFormat: 'hh:mm A'
		}
		stubCurrentAccount(mockCurrentAccount);
		stubCurrentUser(mockCurrentUser);

		this.statusIncidentSaveStub = sinon.stub(statusIncident, 'save').resolves();
		this.statusIncidentRollbackStub = sinon.stub(statusIncident, 'rollbackAttributes');
		this.store = this.owner.lookup('service:store');
		this.setProperties({
			statusIncident,
			statusPage,
			ticket,
			mockCurrentAccount,
			mockCurrentUser,
			hideResolveConfirmation: sinon.spy(),
			closeModal: sinon.spy(),
		});
		// Stub the async relationship
		const fakeStatuses = A([{ id: 1, name: 'Resolved' }]);
		sinon.stub(statusPage, 'incidentsUpdateStatuses').value(Promise.resolve(fakeStatuses));
		
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:current-user');
	});

	function endedAtTimePickerScope() {
		const ea = statusIncidentResolveForm.form.endedAt;
		return `${ea.scope} ${ea.time.scope}`;
	}

	test('it renders', async function (assert) {
		await renderComponent();
		assert.equal(statusIncidentResolveForm.title.text, t('fs.status_page.incident.resolve.header'), 'Title is rendered');
		assert.equal(statusIncidentResolveForm.description.text, t('fs.status_page.incident.resolve.description'), 'Description is rendered');
		assert.equal(statusIncidentResolveForm.form.endedAt.label.text, `${t('fs.status_page.incident.form.resolved_on')} *`, 'Ended at field is rendered');
		assert.equal(statusIncidentResolveForm.form.footer.cancelButton.text, t('fs.common.cancel'), 'Cancel button is rendered');
		assert.equal(statusIncidentResolveForm.form.footer.resolveButton.text, t('fs.common.resolve'), 'Resolve button is rendered');
  });

	test('should resolve incident', async function(assert) {
		const successToaster = spyFlashMessage('success');
		await renderComponent();

		await statusIncidentResolveForm.form.footer.resolveButton.click();

		assert.ok(
			successToaster.calledOnceWithExactly(t('fs.status_page.incident.resolve.success')),
			'Status page incident resolved successfully'
		);
		assert.ok(this.closeModal.calledOnce, 'closeModal action is called');
		assert.ok(this.hideResolveConfirmation.calledOnce, 'hideResolveConfirmation action is called');
	});

	skip('should render validation error', async function(assert) {
		this.statusIncident.set('startedAt', moment().add(-1, 'days').toISOString());
		await renderComponent();
		await statusIncidentResolveForm.form.endedAt.clearDate.click();
		await statusIncidentResolveForm.form.footer.resolveButton.click();
		assert.equal(statusIncidentResolveForm.form.endedAt.error.text, "This field can't be blank", 'Validation error is rendered');

		const date = moment(this.statusIncident.startedAt);
		const formattedDate = date.format('YYYY-MM-DD');

		// add date time before start date time
		await basicDropdownClickTrigger(`[data-test-field-name="endedAt"]`);
		await click(`[data-test-field-name="endedAt"] [data-date="${formattedDate}"]`);
		await selectTime(endedAtTimePickerScope(), '12:00 AM');
		await statusIncidentResolveForm.form.footer.resolveButton.click();

		assert.equal(statusIncidentResolveForm.form.endedAt.error.text, t('fs.status_page.tickets.widget.incident.validation.after_started_at_with_date', {
			dateTime: moment(this.statusIncident.startedAt).format(`${this.mockCurrentAccount.accountDateFormat} ${this.mockCurrentUser.userTimeFormat}`)
		}), 'End date time should be after start date time');
	});

	test('should close modal when cancel button is clicked', async function(assert) {
		await renderComponent();
		await statusIncidentResolveForm.form.footer.cancelButton.click();
		assert.ok(this.hideResolveConfirmation.calledOnce, 'resolve modal is closed');
	});


	test('should resolve incident without status update', async function (assert) {
		await renderComponent();
		await statusIncidentResolveForm.form.endedAt.inputField.fillIn(moment().format('DD-MMM-YYYY'));

		// Should show status and message fields
		assert.ok(statusIncidentResolveForm.form.statusId.isPresent, 'Status field should be visible');
		assert.ok(statusIncidentResolveForm.form.message.isPresent, 'Message field should be visible');
		
		await statusIncidentResolveForm.form.footer.resolveButton.click();
		
		// Should resolve incident and create status update
		assert.ok(this.statusIncidentSaveStub.calledOnce, 'statusIncident.save should be called');
	});

	test('should resolve incident with custom status when statusId is provided', async function (assert) {
		const sinon = getSinonContext();
		
		const createRecordStub = sinon.stub(this.store, 'createRecord');
		const statusUpdateModel = { save: sinon.stub().resolves() };
		createRecordStub.returns(statusUpdateModel);
		
		await renderComponent();
		await waitFor('[data-test-field-name="endedAt"]');
		await waitFor('[data-test-field-name="statusId"]');
		
		// Select status from dropdown using the same pattern as updates form
		await statusIncidentResolveForm.form.statusId.openDropdown();
		await statusIncidentResolveForm.form.statusId.options[0].click();
		
		// Fill in custom message
		await statusIncidentResolveForm.form.message.inputField.fillIn('Custom resolution message');
		
		await statusIncidentResolveForm.form.footer.resolveButton.click();
		
		assert.ok(statusUpdateModel.save.calledOnce, 'Should save status update');
	});

	// ERROR HANDLING TESTS
	test('should handle error when loading status field config fails', async function (assert) {
		const sinon = getSinonContext();
		const errorToaster = spyFlashMessage('danger');
		
		// Override the stub to reject with an error
		const statusPageStub = sinon.stub(this.statusPage, 'incidentsUpdateStatuses').get(function() {
			return Promise.reject(new Error('API Error'));
		});
		
		await renderComponent();
		await waitFor('[data-test-field-name="endedAt"]');
		
		// Wait a bit for the async task to complete and handle the error
		await new Promise(resolve => resolve());
		// Should show error toaster when setIncidentResolveFieldConfig fails
		assert.ok(errorToaster.calledOnce, 'Error toaster should be shown');
		// Restore the stub
		statusPageStub.restore();
	});

	test('should handle error when status update save fails', async function (assert) {
		const sinon = getSinonContext();
		
		const createRecordStub = sinon.stub(this.store, 'createRecord');
		const statusUpdateModel = { 
			save: sinon.stub().rejects(new Error('Save failed'))
		};
		createRecordStub.returns(statusUpdateModel);
		
		const errorToaster = spyFlashMessage('danger');
		
		await renderComponent();
		
		await statusIncidentResolveForm.form.footer.resolveButton.click();
		
		// Should handle the error and show error message
		assert.ok(errorToaster.calledOnce, 'Error toaster should be shown when status update save fails');
	});

	module('ASM — Notify subscribers toggle when enabled', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ ...this.mockCurrentAccount, temp_features: ['itom_sp_asm'] });
		});

		test('[test-id: 61821061] shows Notify subscribers toggle when ASM enabled', async function (assert) {
			await renderComponent();

			assert.ok(statusIncidentResolveForm.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is rendered in resolve flow');
		});

		test('[test-id: 61821063] resolve flow defaults Notify subscribers to ON', async function (assert) {
			await renderComponent();

			assert.ok(
				statusIncidentResolveForm.notifySubscribersToggle.checkbox.isChecked,
				'Notify subscribers toggle is ON by default (notify_channels [1])'
			);
		});
	});

	module('ASM — Notify subscribers toggle when disabled', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ ...this.mockCurrentAccount, temp_features: [] });
		});

		test('[test-id: 61821061] does NOT show Notify subscribers toggle when ASM disabled', async function (assert) {
			await renderComponent();

			assert.notOk(statusIncidentResolveForm.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is absent when ASM disabled');
		});
		test('[test-id: 61824994][FCT] Resolve time picker re-selection preserves displayed time', async function (assert) {
			const timeScope = endedAtTimePickerScope();
			await renderComponent();
			await selectTime(timeScope, '03:00 PM');
			await selectTime(timeScope, '03:00 PM');
			const sel =
				statusIncidentResolveForm.form.endedAt.selectedTimeLabel.text.trim();
			assert.strictEqual(sel, '03:00 PM', 'Re-selection preserves value');
		});

		test('[test-id: 61824998][FCT] Manual non–15-minute time is accepted without snapping (resolve endedAt)', async function (assert) {
			const timeScope = endedAtTimePickerScope();
			await renderComponent();
			// allowCreateOnBlur: blur via clicking the modal title (EPS focus-out).
			await selectTime(timeScope, '10:22 AM', {
				mode: 'search',
				confirmSelector: '.confirmation-side-modal-title',
			});

			const sel =
				statusIncidentResolveForm.form.endedAt.selectedTimeLabel.text.trim();

			assert.strictEqual(
				sel,
				'10:22 AM',
				'Manually entered 10:22 AM is kept (allowCreateOnBlur)'
			);
		});

		test('[test-id: 61825000, 61825008] End before start shows validation on resolve form', async function (assert) {
			const endedPo = statusIncidentResolveForm.form.endedAt;
			const started = moment().hours(14).minutes(30).seconds(0).milliseconds(0);
			this.statusIncident.set('startedAt', started.toISOString());
			await renderComponent();
			const formattedDate = started.format('YYYY-MM-DD');

			await basicDropdownClickTrigger(endedPo.scope);
			await click(`${endedPo.scope} [data-date="${formattedDate}"]`);
			await selectTime(endedAtTimePickerScope(), '08:30 AM');
			await settled();

			await statusIncidentResolveForm.form.footer.resolveButton.click();

			assert.ok(
				statusIncidentResolveForm.form.endedAt.error.text.length > 0,
				'Validation prevents resolve when ended before started'
			);
			assert.strictEqual(this.statusIncidentSaveStub.callCount, 0, 'save not invoked');
		});
	});
});
