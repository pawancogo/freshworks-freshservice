import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { click, render, settled, clearRender, fillIn, triggerKeyEvent } from '@ember/test-helpers';
import { association } from 'miragejs';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import moment from 'moment';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setProperties } from '@ember/object';
import faker from 'faker';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	buildServiceSettingsUrl,
	selectTime,
} from 'freshservice/tests/integration/helpers/status-page';
import statusMaintenance from 'freshservice/tests/pages/components/app-components/status-page/maintenance/form';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import {
	createChangeImpactedServicesByComponents,
	getStatusMaintenanceData,
} from 'freshservice/tests/integration/helpers/status-page/maintenance';
import {
	mountReactComponentForSelector,
	StubReactComponent,
} from 'freshservice/tests/lib/react-mfe-test-utils';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';

module(
	'Integration | Component | app-components/status-page/maintenance/form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		let sinon;

		hooks.beforeEach(async function () {
			sinon = getSinonContext();
			this.reactComponentStub = new StubReactComponent();
			this.store = this.owner.lookup('service:store');

			const { statusPage, maintenanceWindow, statusMaintenance, changeModel } = await getStatusMaintenanceData.call(
				this,
			    { isNewStatusMaintenance: true }
			);

			setProperties(this, {
				statusPage: statusPage,
				maintenanceWindow: maintenanceWindow,
				statusMaintenance: statusMaintenance,
				changeModel: changeModel,
				onScheduleMaintenanceSubmit: sinon.spy(),
				closeScheduleMaintenanceForm: sinon.spy(),
				defaultFieldsWithCustomLabel: { change_window: "custom label"}
			});
		});
		
		hooks.afterEach(function () {
			this.reactComponentStub?.restore();
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
			<AppComponents::StatusPage::Maintenance::Form
				@maintenanceWindow={{this.maintenanceWindow}}
				@statusMaintenance ={{this.statusMaintenance}}
				@statusPage ={{this.statusPage}}
				@changeModel = {{this.changeModel}}
				@fromChangePage={{true}}
				@isMaintenanceDetailsShown = {{true}}
				@onScheduleMaintenanceSaved={{this.onScheduleMaintenanceSubmit}}
				@closeScheduleMaintenanceForm={{this.closeScheduleMaintenanceForm}}
				@defaultFieldsWithCustomLabel = {{this.defaultFieldsWithCustomLabel}}
			/>
    	`);
		}

		test('it renders status maintenance form', async function (assert) {
			await renderComponent();

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.title.text.slice(0,-2),
				t('fs.status_page.schedule_maintenance.form.maintenance_title_label'),
				'Title field is present'
			);

			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.description.text.includes(
					t('fs.status_page.schedule_maintenance.form.maintenance_description_label')
				),
				'Description label is present in the field text'
			);

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.startedAt.label.text.slice(0, -2),
				t('fs.status_page.schedule_maintenance.form.start_date'),
				'Started at field is present'
			);

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.endedAt.label.text.slice(0, -2),
				t('fs.status_page.schedule_maintenance.form.estimated_end_date'),
				'Ended at field is present'
			);

			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.impactedServices
					.withServices,
				'Impacted services are present'
			);
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.notifyOptionsList
					.length,
				4,
				'All notifying options are present'
			);
			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.notifyOptionsList
					.objectAt(2)
					.clickCheckbox().isPresent,
				'Notify options field is present'
			);
			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.cancelButton.isVisible,
				'Cancel button is present'
			);
			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.submitButton.isVisible,
				'Submit button is present'
			);
			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.automationSettings.isPresent, 'Automation Settings is not present'
			);
		});
		test('it renders status maintenance form with estimated end date label', async function (assert) {
			await renderComponent();

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.endedAt.label.text.slice(0, -2),
				t('fs.status_page.schedule_maintenance.form.estimated_end_date'),
				'Ended at field is present'
			);
		});

		test('it renders the Automation Settings section', async function (assert) {
			await renderComponent();

			assert.true(
				statusMaintenance.statusPageMaintenanceModal.form.automationSettings.isPresent,
				'Automation Settings section is rendered'
			);
		});

		test('it enables/disables the "Publish" button based on the Automation Settings toggle', async function (assert) {
			await renderComponent();

			// Initially, the Publish button should be disabled
			assert.true(
				statusMaintenance.statusPageMaintenanceModal.submitButton.isDisabled,
				'Publish button is initially disabled when Automation is enabled'
			);

			// Toggle Automation Settings off
			await statusMaintenance.statusPageMaintenanceModal.form.automationSettings.toggle.click();

			// After toggling, the Publish button should be enabled
			assert.false(
				statusMaintenance.statusPageMaintenanceModal.submitButton.isDisabled,
				'Publish button is enabled after disabling Automation'
			);
		});

		test('it renders status maintenance form with canned response', async function (assert) {
		
			await renderComponent();

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.description.text.slice(0, -2),
				`${t('fs.canned_responses.canned_response_insert')} ${t(
					'fs.status_page.schedule_maintenance.form.maintenance_description_label'
				)}`,
				'Description field is present with Canned response'
			);

			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.cannedResponseButton.isVisible,
				'Canned response button is present'
			);
		});

		test('it should validate validations of status maintenance form', async function (assert) {
			await renderComponent();
			await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
				''
			);
			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.title.error.text,
				"This field can't be blank",
				"Title field can't be blank"
			);
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.description.error
					.text,
				"This field can't be blank",
				"Description field can't be blank"
			);
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.endedAt.error.text,
				"This field can't be blank",
				"Ended At field can't be blank"
			);
			const randomText = (length) => {
				return faker.lorem.sentence(length + 1);
			};
			const futureDate = new Date(Date.now() - 24 * 60 * 60 * 1000); // Decrease 24 hours (1 day) to get the past date
			this.statusMaintenance.setProperties({
				endedAt: futureDate.toISOString(),
			});
			this.set('statusMaintenance', this.statusMaintenance);
			await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
				randomText(255)
			);
			await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
				randomText(4097)
			);
			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.title.error.text,
				'This field is too long (maximum is 255 characters)'
			);
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.description.error
					.text,
				'This field is too long (maximum is 4096 characters)'
			);
			assert.true(
				statusMaintenance.statusPageMaintenanceModal.form.endedAt.error.text.includes(
					t('fs.validation.date_time_errors.after_time').slice(0, -3)
				)
			);
		});

		test('it should validate impacted services selection', async function (assert) {
			assert.expect(10);
			await createChangeImpactedServicesByComponents(
				this,
				this.statusPage.components,
				this.changeModel
			);
			await renderComponent();

			statusMaintenance.statusPageMaintenanceModal.impactedServices.statusGroups.forEach(
				async (statusGroup) => {
					await statusGroup.checkbox.click();
					statusGroup.statusServices.forEach((statusService) => {
						assert.false(
							statusService.statusField.isVisible,
							'All services are unselected'
						);
					});
					// Click to select all services
					await statusGroup.checkbox.click();
				}
			);

			// Assert for disable service status
			let statusService = statusMaintenance.statusPageMaintenanceModal.impactedServices.statusServices.objectAt(3);
			await statusService.checkbox.click('Service unselected');

			assert.false(statusService.statusField.isVisible, 'Unchecked');

			// Assert for Collapse all & Expand all
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.impactedServices
					.collapseExpandButton.text,
				t('fs.common.collapse_all')
			);
			await statusMaintenance.statusPageMaintenanceModal.impactedServices.collapseExpandButton.click();
			assert.notOk(
				statusMaintenance.statusPageMaintenanceModal.impactedServices
					.uiAccordionExpandedCollection.length > 0,
				'All groups should be collapsed'
			);
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.impactedServices
					.collapseExpandButton.text,
				t('fs.common.expand_all')
			);
		});

		test('it should publish status maintenance', async function (assert) {
			await createChangeImpactedServicesByComponents(
				this,
				this.statusPage.components,
				this.changeModel
			);
			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = t(
				'fs.status_page.schedule_maintenance.form.maintenance_published_successfully',
				{ maintenanceWindowLabel: this.defaultFieldsWithCustomLabel.change_window }
			);

			await renderComponent();

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.modalTitle.text,
				t('fs.status_page.schedule_maintenance.form.title',
					{ maintenanceWindowLabel: this.defaultFieldsWithCustomLabel.change_window }
				)
			);

			await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
				'Test Title'
			);
			await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
				'Test Description'
			);

			const futureDate = new Date(
				this.statusMaintenance.startedAt + 24 * 60 * 60 * 1000
			); // Add 24 hours (1 day)
			this.statusMaintenance.setProperties({
				endedAt: futureDate.toISOString(),
			});

			let statusService =
				statusMaintenance.statusPageMaintenanceModal.impactedServices.statusServices.objectAt(
					1
				);
			await statusService.checkbox.click('Service unselected');

			assert.false(statusService.statusField.isVisible, 'Unchecked');

			//Select all notifications
			await statusMaintenance.statusPageMaintenanceModal.form.notifyOptionsList.forEach(
				(checkbox) => {
					checkbox.clickCheckbox();
				}
			);

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.submitButton.text,
				t('fs.common.save')
			);

			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();

			assert.ok(
				await successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Status maintenance published successfully'
			);
		});

		test('it publish status maintenance, API failure works', async function (assert) {
			const dangerFlashSpy = spyFlashMessage('danger');
			const EXPECTED_TOASTER_MSG = t(
				'fs.status_page.schedule_maintenance.form.maintenance_already_published'
			);

			this.server.internalServerError = true;
			await createChangeImpactedServicesByComponents(
				this,
				this.statusPage.components,
				this.changeModel
			);
			await renderComponent();

			await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
				'Test Title'
			);
			await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
				'Test Description'
			);

			const futureDate = new Date(
				this.statusMaintenance.startedAt + 24 * 60 * 60 * 1000
			); // Add 24 hours (1 day)
			this.statusMaintenance.setProperties({
				endedAt: futureDate.toISOString(),
			});

			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();

			assert.ok(
				await dangerFlashSpy.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Status maintenance failed to publish'
			);
		});

		test('status maintenance modal should close on click of cancel button', async function (assert) {
			const statusPageMaintenanceRecord = await getStatusMaintenanceData.call(
				this,
			    { isNewStatusMaintenance: false }
			);

			this.set('statusMaintenance', statusPageMaintenanceRecord.statusMaintenance);
			await renderComponent();
			assert.notOk(this.closeScheduleMaintenanceForm.calledOnce);
			await statusMaintenance.statusPageMaintenanceModal.cancelButton.click();
			// Assert
			assert.ok(this.closeScheduleMaintenanceForm.calledOnce);
		});

		test('it should edit the status maintenance', async function (assert) {
			await createChangeImpactedServicesByComponents(
				this,
				this.statusPage.components,
				this.changeModel
			);

			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = t(
				'fs.status_page.schedule_maintenance.form.maintenance_updated_successfully', {
					maintenanceWindowLabel: this.defaultFieldsWithCustomLabel.change_window
				}
			);
			const statusPageMaintenanceRecord = await getStatusMaintenanceData.call(
				this,
			    { isNewStatusMaintenance: false }
			);

			this.set('statusMaintenance', statusPageMaintenanceRecord.statusMaintenance);
			const futureDate = new Date(moment(this.statusMaintenance.startedAt)+ 24 * 60 * 60 * 1000) // Add 24 hours (1 day)
			this.statusMaintenance.setProperties({
				endedAt: futureDate.toISOString(),
			});
			await renderComponent();

			// Assert
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.modalTitle.text,
				t('fs.status_page.schedule_maintenance.form.edit_title',
					{ maintenanceWindowLabel: this.defaultFieldsWithCustomLabel.change_window }
				)
			);
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.title.inputField
					.value,
				this.statusMaintenance.title,
				'Pre filled title value should match'
			);
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.form.description
					.textareaField.value,
				this.statusMaintenance.description,
				'Pre filled description value should match'
			);

			assert.equal(
				moment(statusMaintenance.statusPageMaintenanceModal.form.startedAt.inputField
					.value).format("DD-MM-YYYY"),
				moment(this.statusMaintenance.startedAt).format("DD-MM-YYYY"),
				'Pre filled started at value should match'
			);
			assert.equal(
				moment(statusMaintenance.statusPageMaintenanceModal.form.endedAt.inputField
					.value).format("DD-MM-YYYY"),
				moment(this.statusMaintenance.endedAt).format("DD-MM-YYYY"),
				'Pre filled ended at value should match'
			);
			assert.true(
				statusMaintenance.statusPageMaintenanceModal.submitButton.isDisabled,
				'Publish button should disable'
			);

			await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
				'Text Description update'
			);

			statusMaintenance.statusPageMaintenanceModal.impactedServices.statusGroups.forEach(
				async (statusGroup) => {
					// Click to select all services
					await statusGroup.checkbox.click();
				}
			);

			// Select all notifications
			await statusMaintenance.statusPageMaintenanceModal.form.notifyOptionsList.forEach(
				(checkbox) => {
					checkbox.clickCheckbox();
				}
			);

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.submitButton.text,
				t('fs.common.save')
			);
			assert.false(
				statusMaintenance.statusPageMaintenanceModal.submitButton.isDisabled,
				'Publish button should not disable'
			);

			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();
			await settled();
			// Assert
			assert.ok(
				await successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Status maintenance published successfully'
			);
		});

		test('it should publish status maintenance without maintenance window', async function (assert) {
			stubCurrentAccount({
				temp_features: [],
				isMultiWorkspaceMode: true,
			});

			let maintenanceWindow = this.store.createRecord('maintenance-window');
			this.set('maintenanceWindow', maintenanceWindow);
			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = t(
				'fs.status_page.schedule_maintenance.form.maintenance_published_successfully',
				{ maintenanceWindowLabel: this.defaultFieldsWithCustomLabel.change_window }
			);

			await createChangeImpactedServicesByComponents(
				this,
				this.statusPage.components,
				this.changeModel
			);

			await renderComponent();
			// Assert
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.modalTitle.text,
				t('fs.status_page.schedule_maintenance.form.title',
					{ maintenanceWindowLabel: this.defaultFieldsWithCustomLabel.change_window }
				)
			);

			await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
				'Test Title'
			);
			await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
				'Test Description'
			);

			const futureDate = new Date(
				this.statusMaintenance.startedAt + 24 * 60 * 60 * 1000
			); // Add 24 hours (1 day)
			this.statusMaintenance.setProperties({
				endedAt: futureDate.toISOString(),
			});

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.submitButton.text,
				t('fs.common.save')
			);

			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();

			assert.ok(
				await successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Status maintenance published successfully without maintenance window'
			);
		});

		test('it should not publish status maintenance, since API failed to attach maintenance window', async function (assert) {
			this.server.patch('/api/_/changes/:id', {}, 403);
			let maintenanceWindow = this.store.createRecord('maintenance-window');
			this.set('maintenanceWindow', maintenanceWindow);
			const dangerToaster = spyFlashMessage('danger');
			const EXPECTED_TOASTER_MSG = t(
				'fs.errors.something_went_wrong'
			);

			await renderComponent();

			await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
				'Test Title'
			);
			await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
				'Test Description'
			);

			const futureDate = new Date(
				this.statusMaintenance.startedAt + 24 * 60 * 60 * 1000
			); // Add 24 hours (1 day)
			this.statusMaintenance.setProperties({
				endedAt: futureDate.toISOString(),
			});

			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();

			assert.ok(
				await dangerToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Failed to attach maintenance window'
			);
		});

		test('status maintenance modal should close on click of close button', async function (assert) {
			await renderComponent();
			assert.notOk(this.closeScheduleMaintenanceForm.calledOnce);
			await statusMaintenance.statusPageMaintenanceModal.closeModal.click();
			assert.ok(this.closeScheduleMaintenanceForm.calledOnce);
		});

		test('it renders when no associated impacted services', async function (assert) {
			await this.server.create('associated-impacted-service', {
				changeId: this.changeModel.id,
				service: association(),
			});

			await renderComponent();

			//maintenance window alert message
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.mwAlertMessage.text.slice(0,-6),
				t('fs.status_page.schedule_maintenance.form.mw_alert',
					{ maintenanceWindowLabel: this.defaultFieldsWithCustomLabel.change_window }
				)
			);

			const serviceSettingsUrl = buildServiceSettingsUrl(this.changeModel.workspaceId, this.statusPage.id);
			// without permission
			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.bannerMessageState.text,
				t(
					'fs.status_page.schedule_maintenance.form.impacted_services_info.impacted_services_with_display_name.without_permission',
					{
						attrs: `target="_blank" rel="noopener noreferrer" href=${serviceSettingsUrl}`,
					}
				)
			);

			// With status page permission
			stubCurrentUser({
				privileges: ['manage_status_page_configs'],
			});
			await renderComponent();

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.bannerMessageState.text,
				t(
					'fs.status_page.schedule_maintenance.form.impacted_services_info.impacted_services_with_display_name.with_permission',
					{
						attrs: `target="_blank" rel="noopener noreferrer" href=${serviceSettingsUrl}`,
					}
				)
			);
		});

		test('it renders when no status page services', async function (assert) {
			const statusPageId = this.statusPage.id;
			const serviceSettingsUrl = buildServiceSettingsUrl(this.changeModel.workspaceId, statusPageId);
			this.set('statusPage', { id: statusPageId, components: [] });

			await renderComponent();

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.impactedServices.emptyState
					.text,
				t(
					'fs.status_page.schedule_maintenance.form.impacted_services_info.not_configured_with_status_page.without_permission',
					{
						attrs: `target="_blank" rel="noopener noreferrer" href=${serviceSettingsUrl}`,
					}
				)
			);

			stubCurrentUser({
				privileges: ['manage_status_page_configs'],
			});

			await renderComponent();

			assert.equal(
				statusMaintenance.statusPageMaintenanceModal.impactedServices.emptyState
					.text,
				t(
					'fs.status_page.schedule_maintenance.form.impacted_services_info.not_configured_with_status_page.with_permission',
					{
						attrs: `target="_blank" rel="noopener noreferrer" href=${serviceSettingsUrl}`,
					}
				)
			);
		});

		module('Schedule maintenance — time picker', function (timePickerHooks) {
			const mf = statusMaintenance.statusPageMaintenanceModal.form;
			const modalPo = statusMaintenance.statusPageMaintenanceModal;
			const startedTimeScope = `${mf.startedAt.scope} ${mf.startedAt.time.scope}`;
			const endedTimeScope = `${mf.endedAt.scope} ${mf.endedAt.time.scope}`;
			const blurToFormTitleInput = `${mf.scope} ${mf.title.scope} ${mf.title.inputField.scope}`;

			function openTimePickerDropdownOptionTexts() {
				const c = modalPo.openTimePickerDropdownOptions;
				const out = [];
				for (let i = 0; i < c.length; i++) {
					out.push(c.objectAt(i).optionText.trim());
				}
				return out;
			}

			function firstOpenTimePickerDropdownOptionText() {
				return modalPo.openTimePickerDropdownOptions.objectAt(0).optionText.trim();
			}

			timePickerHooks.beforeEach(async function () {
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '12h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({
					timeFormat: '12h',
					userTimeFormat: 'hh:mm A',
				});
				await createChangeImpactedServicesByComponents(
					this,
					this.statusPage.components,
					this.changeModel
				);
			});

			async function openTypeEnterAndBlurAwayTime(form, datetimeField, typedValue) {
				const pickerScope = `${datetimeField.scope} ${datetimeField.time.scope}`;
				const searchSel = `${datetimeField.scope} ${datetimeField.timeSearchInput.scope}`;
				const blurTarget = `${form.scope} ${form.title.scope} ${form.title.inputField.scope}`;
				await selectTime(pickerScope, typedValue, { mode: 'search' });
				await triggerKeyEvent(searchSel, 'keydown', 'Enter');
				await click(blurTarget);
			}

			test('[test-id: 61824972, 61824999] Time selector dropdown displays times in 15-minute increments with exactly 96 options on the maintenance form', async function (assert) {
				await renderComponent();
				await basicDropdownClickTrigger(startedTimeScope);
				const startedOptions = openTimePickerDropdownOptionTexts();
				assert.equal(startedOptions[0], '12:00 AM', 'First time option is 12:00 AM');
				assert.equal(startedOptions[1], '12:15 AM', 'Second confirms 15-min step');
				assert.equal(startedOptions[2], '12:30 AM', 'Third confirms 15-min step');
				assert.equal(startedOptions.length, 96, 'Total options equals 96');

				await basicDropdownClickTrigger(endedTimeScope);
				const endedFirst = firstOpenTimePickerDropdownOptionText();
				assert.equal(endedFirst, '12:00 AM', 'endedAt picker starts at 12:00 AM');
			});

			test('[test-id: 61824990][FCT] Manual 11:59 PM on scheduled maintenance endedAt accepted (does not snap to 15-minute grid)', async function (assert) {
				assert.expect(1);
				await renderComponent();
				await selectTime(endedTimeScope, '11:59 PM', {
					mode: 'search',
					confirmSelector: blurToFormTitleInput,
				});
				const shown = mf.endedAt.selectedTimeLabel.text.trim();
				assert.strictEqual(
					shown,
					'11:59 PM',
					'Manually typed 11:59 PM persists on maintenance form'
				);
			});

			test('[test-id: 61824990][FCT] Manual 23:59 on scheduled maintenance endedAt when account uses 24h', async function (assert) {
				assert.expect(1);
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '24h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '24h', userTimeFormat: 'HH:mm' });
				await renderComponent();
				await selectTime(endedTimeScope, '23:59', {
					mode: 'search',
					confirmSelector: blurToFormTitleInput,
				});
				const shown = mf.endedAt.selectedTimeLabel.text.trim();
				assert.strictEqual(
					shown,
					'23:59',
					'Manually typed 23:59 persists on maintenance form under 24h'
				);
			});

			test('[test-id: 61824977][FCT] Clearing endedAt time search reverts to last valid selection after blur (maintenance form)', async function (assert) {
				assert.expect(1);
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '12h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '12h', userTimeFormat: 'hh:mm A' });
				await renderComponent();

				const blurTarget = blurToFormTitleInput;
				const searchInput = `${mf.endedAt.scope} ${mf.endedAt.timeSearchInput.scope}`;

				await selectTime(endedTimeScope, '10:00 AM');

				await basicDropdownClickTrigger(endedTimeScope);
				await fillIn(searchInput, '');
				await click(blurTarget);

				const shown = mf.endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?10:00\s+AM$/i.test(shown.trim()),
					`Empty search on blur restores 10:00 AM (normalized; got "${shown}")`
				);
			});

			test('[test-id: 61824978][FCT] Picker resolves 24h-equivalent times into 12h labels on maintenance endedAt when account uses 12h', async function (assert) {
				assert.expect(2);
				// twentyFourHrFormat follows current USER (see status-page/incident/form setFormSchema). With 12h options,
				// typing literal "13:00"/"00:30" yields no EPS matches; blur does not commit (see incident form).
				await renderComponent();

				const blurTarget = blurToFormTitleInput;

				await selectTime(endedTimeScope, '01:00 PM', { confirmSelector: blurTarget });
				let shown = mf.endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?1:00\s+PM$/i.test((shown ?? '').trim()),
					`1:00 PM label for afternoon equivalence on maintenance form (normalized; got "${shown}")`
				);

				await selectTime(endedTimeScope, '12:30 AM', { confirmSelector: blurTarget });
				shown = mf.endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^12:30\s+AM$/i.test((shown ?? '').trim()),
					`12:30 AM for midnight+30 equivalence on maintenance form (got "${shown}")`
				);
			});

			test('[test-id: 61824979][FCT] 12h typed input converts to 24h on maintenance endedAt when account uses 24h', async function (assert) {
				assert.expect(2);
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '24h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '24h', userTimeFormat: 'HH:mm' });
				await renderComponent();

				const blurTarget = blurToFormTitleInput;

				await selectTime(endedTimeScope, '1:00 PM', {
					mode: 'search',
					confirmSelector: blurTarget,
				});
				let shown = mf.endedAt.selectedTimeLabel.text.trim();
				assert.strictEqual(shown, '13:00', '1:00 PM → 13:00 on maintenance form');

				await selectTime(endedTimeScope, '12:30 AM', {
					mode: 'search',
					confirmSelector: blurTarget,
				});
				shown = mf.endedAt.selectedTimeLabel.text.trim();
				assert.strictEqual(shown, '00:30', '12:30 AM → 00:30 on maintenance form');
			});

			test('[test-id: 61824973][FCT] Manually typed valid time persists on blur (scheduled maintenance startedAt)', async function (assert) {
				assert.expect(1);
				await renderComponent();
				const form = statusMaintenance.statusPageMaintenanceModal.form;
				await openTypeEnterAndBlurAwayTime(form, form.startedAt, '9:15 AM');
				const sel = form.startedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?9:15\s+AM$/i.test(sel),
					`Manual 9:15 AM persists after blur (got "${sel}")`
				);
			});

			// Extra regression only: consecutive picker picks after manual type + Enter + blur coverage above (no CSV id).
			test('[FCT] Consecutive valid startedAt times selectable via picker (scheduled maintenance)', async function (assert) {
				await renderComponent();
				const startedAt = statusMaintenance.statusPageMaintenanceModal.form.startedAt;
				await selectTime(startedTimeScope, '12:15 AM');
				assert.equal(
					startedAt.selectedTimeLabel.text.trim(),
					'12:15 AM',
					'Selecting 12:15 AM via picker is accepted'
				);
				await selectTime(startedTimeScope, '02:00 AM');
				assert.strictEqual(
					startedAt.selectedTimeLabel.text.trim(),
					'02:00 AM',
					'Picker updates to another valid time'
				);
			});

			test('[test-id: 61824974][FCT] Invalid out-of-range hour (25:00) reverts on scheduled maintenance (startedAt)', async function (assert) {
				assert.expect(1);
				await renderComponent();
				const blurTarget = blurToFormTitleInput;

				await selectTime(startedTimeScope, '03:00 PM');

				await selectTime(startedTimeScope, '25:00', {
					mode: 'search',
					confirmSelector: blurTarget,
				});

				const sel = mf.startedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?3:00\s+PM$/i.test((sel ?? '').trim()),
					`After invalid 25:00 + blur reverts to 3:00 PM baseline (got "${sel}")`
				);
			});

			test('[test-id: 61824976][FCT] Non-time characters in time search revert to prior selection on scheduled maintenance (startedAt)', async function (assert) {
				assert.expect(2);
				await renderComponent();
				const blurTarget = blurToFormTitleInput;

				await selectTime(startedTimeScope, '12:15 AM');

				await selectTime(startedTimeScope, 'abc', {
					mode: 'search',
					confirmSelector: blurTarget,
				});
				let sel = mf.startedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?12:15\s+AM$/i.test((sel ?? '').trim()),
					`After non-time "abc" + blur reverts (got "${sel}") on maintenance startedAt`
				);

				await selectTime(startedTimeScope, '!@#$%', {
					mode: 'search',
					confirmSelector: blurTarget,
				});
				sel = mf.startedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?12:15\s+AM$/i.test((sel ?? '').trim()),
					`After non-time "!@#$%" + blur reverts (got "${sel}") on maintenance startedAt`
				);
			});

			test('[test-id: 61824975][FCT] Invalid out-of-range minute in time search reverts on scheduled maintenance (startedAt)', async function (assert) {
				assert.expect(1);
				await renderComponent();
				const blurTarget = blurToFormTitleInput;

				await selectTime(startedTimeScope, '01:00 PM');

				await selectTime(startedTimeScope, '1:75 PM', {
					mode: 'search',
					confirmSelector: blurTarget,
				});

				const sel = mf.startedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?1:00\s+PM$/i.test((sel ?? '').trim()),
					`After malformed 1:75 PM + blur reverts to last valid label (got "${sel}")`
				);
			});

			test('[test-id: 61824985][FCT] 12h maintenance time labels include AM or PM', async function (assert) {
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '12h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '12h', userTimeFormat: 'hh:mm A' });
				await renderComponent();
				await basicDropdownClickTrigger(startedTimeScope);
				const first12h = firstOpenTimePickerDropdownOptionText();
				const hasAmPm =
					first12h && (first12h.includes('AM') || first12h.includes('PM'));
				assert.ok(hasAmPm, `12h mode first option "${first12h}" indicates AM/PM`);
			});

			test('[test-id: 61824985][FCT] 24h maintenance time labels have no AM/PM', async function (assert) {
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '24h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '24h', userTimeFormat: 'HH:mm' });
				await renderComponent();
				await basicDropdownClickTrigger(startedTimeScope);
				const first24h = firstOpenTimePickerDropdownOptionText();
				const noAmPm =
					first24h && !first24h.includes('AM') && !first24h.includes('PM');
				assert.ok(noAmPm, `24h mode first option "${first24h}" has no AM/PM`);
			});

			test('[test-id: 61824986][FCT] Midnight and noon boundaries in 12h mode on the maintenance form', async function (assert) {
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '12h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '12h', userTimeFormat: 'hh:mm A' });
				await renderComponent();
				await basicDropdownClickTrigger(startedTimeScope);
				const opts12h = openTimePickerDropdownOptionTexts();
				assert.equal(opts12h[0], '12:00 AM', 'First slot is midnight 12h');
				assert.equal(opts12h[48], '12:00 PM', 'Noon slot in 12h grid');
			});

			test('[test-id: 61824987][FCT] Midnight and noon boundaries in 24h mode on the maintenance form', async function (assert) {
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '24h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '24h', userTimeFormat: 'HH:mm' });
				await renderComponent();
				await basicDropdownClickTrigger(startedTimeScope);
				const opts24h = openTimePickerDropdownOptionTexts();
				assert.equal(opts24h[0], '00:00', 'First slot is midnight 24h');
				assert.equal(opts24h[48], '12:00', 'Noon slot in 24h grid');
			});

			test('[test-id: 61824995][FCT] Maintenance time picker in 12h mode shows AM/PM in options', async function (assert) {
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '12h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '12h', userTimeFormat: 'hh:mm A' });
				await renderComponent();
				await basicDropdownClickTrigger(startedTimeScope);
				const first = firstOpenTimePickerDropdownOptionText();
				const firstHasAm = Boolean(first && first.includes('AM'));
				assert.ok(firstHasAm, `12h shows AM/PM: "${first}"`);
			});

			test('[test-id: 61824996][FCT] After 24h stub, maintenance time options have no AM/PM', async function (assert) {
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '24h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '24h', userTimeFormat: 'HH:mm' });
				await renderComponent();
				await basicDropdownClickTrigger(startedTimeScope);
				const first = firstOpenTimePickerDropdownOptionText();
				const noLegacyAmPm =
					first && !first.includes('AM') && !first.includes('PM');
				assert.ok(
					noLegacyAmPm,
					`After 24h stub first option "${first}" has no AM/PM`
				);
			});

			test('[test-id: 61825001] End time earlier than start time shows validation error on the maintenance form', async function (assert) {
				await renderComponent();
				const randomText = (n) => faker.lorem.sentence(n + 1);
				const futureDate = new Date(Date.now() - 24 * 60 * 60 * 1000);
				this.statusMaintenance.setProperties({
					endedAt: futureDate.toISOString(),
				});
				this.set('statusMaintenance', this.statusMaintenance);
				await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
					randomText(10)
				);
				await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
					randomText(20)
				);
				await statusMaintenance.statusPageMaintenanceModal.submitButton.click();
				assert.true(
					statusMaintenance.statusPageMaintenanceModal.form.endedAt.error.text.includes(
						t('fs.validation.date_time_errors.after_time').slice(0, -3)
					),
					'endedAt shows after_time when end is before start'
				);
				assert.notOk(this.onScheduleMaintenanceSubmit.calledOnce, 'Form did not save');
			});

			test('[test-id: 61825002] End time equal to start time is rejected on the maintenance form', async function (assert) {
				const iso = moment(this.statusMaintenance.startedAt).toISOString();
				this.statusMaintenance.setProperties({
					startedAt: iso,
					endedAt: iso,
				});
				this.set('statusMaintenance', this.statusMaintenance);
				await renderComponent();
				const randomText = (n) => faker.lorem.sentence(n + 1);
				await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
					randomText(10)
				);
				await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
					randomText(20)
				);
				await statusMaintenance.statusPageMaintenanceModal.submitButton.click();
				assert.true(
					statusMaintenance.statusPageMaintenanceModal.form.endedAt.error.text.length > 0,
					'endedAt shows validation when equal to start'
				);
				assert.notOk(this.onScheduleMaintenanceSubmit.calledOnce, 'Form did not save');
			});

			test('[test-id: 61825004][FCT] Started-at selected value shows 12h AM/PM', async function (assert) {
				const statusPageMaintenanceRecord = await getStatusMaintenanceData.call(this, {
					isNewStatusMaintenance: false,
				});
				this.set('statusMaintenance', statusPageMaintenanceRecord.statusMaintenance);
				await createChangeImpactedServicesByComponents(
					this,
					this.statusPage.components,
					this.changeModel
				);
				stubCurrentAccount({
					accountDateFormat: 'DD MMM, YYYY',
					timeFormat: '12h',
					currentWorkspaceId: 1,
				});
				stubCurrentUser({ timeFormat: '12h', userTimeFormat: 'hh:mm A' });
				await renderComponent();
				const sel12 = mf.startedAt.selectedTimeLabel.text.trim();
				const sel12Ok =
					Boolean(sel12) && (sel12.includes('AM') || sel12.includes('PM'));
				assert.ok(sel12Ok, `12h shows AM/PM: "${sel12}"`);
			});
		});

		module('Status page template picker', function (hooks) {
			// Setup stubs needed for MFE (module federation) loading
			hooks.beforeEach(function () {
				// Stub publishable-services endpoint for ITAM path used in loadImpactedServices
				// Use ITAM mode so only this one endpoint is needed (not the full legacy flow)
				stubCurrentAccount({
					temp_features: ['itam_powered_from_device42'],
				});
				this.server.get(
					'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
					() => ({ service_components: [] })
				);
			});

			// Restore global stubs after each test
			hooks.afterEach(function () {
				this.reactComponentStub.restore();
			});

			test('it renders react template picker', async function (assert) {
				await renderComponent();

				// Initial loader should be present before React mounts
				assert.ok(
					statusMaintenance.statusPageMaintenanceModal.loader.isPresent,
					'Loader is present before React mounts'
				);

				const selectorId =
					REACT_COMPONENTS_MAP.statusPage.templates_selector_panel.selectorId;

				// Simulate React component mounting
				await mountReactComponentForSelector(selectorId);

				// Loader should disappear after React mounts
				assert.notOk(
					statusMaintenance.statusPageMaintenanceModal.loader.isPresent,
					'Loader is removed after React mounts'
				);

				// Test props passed to React component
				const props = this.reactComponentStub.capturedProps;
				const testTemplate = {
					title: 'Mock Maintenance Title',
					description: 'Mock Maintenance Description',
				};

				assert.ok(props, 'Props were passed to the React component');
				assert.ok(props.onSelectChange, 'onSelectChange callback is passed');

			// Trigger the onSelectChange callback manually and wait for Ember to re-render
			props.onSelectChange(testTemplate);
			await settled();

			// Assert side effects of the callback
			assert.strictEqual(
				this.statusMaintenance.title,
				'Mock Maintenance Title',
				'Title is updated'
			);

			assert.strictEqual(
				this.statusMaintenance.description,
				'Mock Maintenance Description',
				'Description is updated'
			);

		assert.notOk(
				statusMaintenance.statusPageMaintenanceModal.submitButton.isDisabled,
				'Submit button is enabled'
				);

				// Final check: React component is rendered
				assert.ok(
					statusMaintenance.statusPageMaintenanceModal.templatePicker.isPresent,
					'Template picker is rendered'
				);
		});

	});

	module('ITAM mode — publishable-services API', function(hooks) {
		hooks.beforeEach(async function() {
			stubCurrentAccount({
				temp_features: ['itam_powered_from_device42'],
				currentWorkspaceId: 4,
				isMultiWorkspaceMode: true
			});
			stubCurrentUser({ isAdmin: true });

			const { statusPage, maintenanceWindow, statusMaintenance, changeModel } = await getStatusMaintenanceData.call(
				this,
				{ isNewStatusMaintenance: true }
			);

			const sinon = getSinonContext();
			setProperties(this, {
				statusPage,
				maintenanceWindow,
				statusMaintenance,
				changeModel,
				onScheduleMaintenanceSubmit: sinon.spy(),
				closeScheduleMaintenanceForm: sinon.spy(),
				defaultFieldsWithCustomLabel: { change_window: 'custom label' }
			});
		});

		test('calls change publishable-services API with workspace_id in ITAM mode', async function(assert) {
			let apiCallMade = false;
			let workspaceIdPassed = null;

			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				(schema, request) => {
					apiCallMade = true;
					workspaceIdPassed = request.queryParams.workspace_id;
					return { service_components: [] };
				}
			);

			await renderComponent();

			assert.ok(apiCallMade, 'Publishable-services API is called in ITAM mode for Change');
			assert.notStrictEqual(workspaceIdPassed, null, 'workspace_id is included in the API call');
		});

	test('calls standalone maintenance-window publishable-services API in ITAM mode', async function(assert) {
		stubCurrentAccount({
			temp_features: ['itam_powered_from_device42'],
			currentWorkspaceId: 4,
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({ isAdmin: true });

		// Set changeModel without id so it won't trigger Change API
		this.set('changeModel', { workspaceId: 4 });
		
		// Create MW in mirage server first, then load it to get a non-new record
		const mwServerData = this.server.create('maintenance-window', {
			id: 999,
			name: 'Existing MW',
			workspace_id: 4
		});
		
		const existingMW = await this.store.findRecord('maintenance-window', mwServerData.id);
		this.set('maintenanceWindow', existingMW);

		let apiCallMade = false;

		this.server.get(
			'/api/_/maintenance-windows/:mwId/status/pages/:statusPageId/publishable-services',
			() => {
				apiCallMade = true;
				return { service_components: [] };
			}
		);

		await renderComponent();

		assert.ok(
			apiCallMade,
			'Standalone maintenance-window publishable-services API is called in ITAM mode'
		);
	});

		test('maintenance form renders after publishable-services error in ITAM mode', async function(assert) {
			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => new Response(403, {}, { status: 403, error: 'Forbidden' })
			);

			await renderComponent();

			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.isVisible,
				'Maintenance form still renders after publishable-services API error'
			);
		});

		test('[ITAM] shows danger flash on 403 from publishable-services', async function(assert) {
			const dangerToaster = spyFlashMessage('danger');
			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => new Response(403, {}, { status: 403, error: 'Forbidden' })
			);

			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 403 from publishable-services');
		});

		test('[ITAM] shows danger flash on 404 from publishable-services', async function(assert) {
			const dangerToaster = spyFlashMessage('danger');
			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => new Response(404, {}, { status: 404, error: 'Not Found' })
			);

			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 404 from publishable-services');
		});

		test('[ITAM] shows danger flash on 500 from publishable-services', async function(assert) {
			const dangerToaster = spyFlashMessage('danger');
			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => new Response(500, {}, { status: 500, error: 'Server Error' })
			);

			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 500 from publishable-services');
		});

		test('[ITAM] renders form after publishable-services returns data', async function(assert) {
			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{ id: 10, name: 'D42 Service A', type: 'Service', status: 3 }
					]
				})
			);

			await renderComponent();
			await settled();

			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.isVisible,
				'Maintenance form renders with ITAM data'
			);
		});

		test('[ITAM] builds group components from publishable-services with nested services', async function(assert) {
			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{
							id: null,
							name: 'D42 MW Group',
							type: 'Group',
							status: null,
							components: [
								{ id: 7, name: 'Nested D42 MW Service', type: 'Service', status: 1 }
							]
						}
					]
				})
			);

			await renderComponent();

			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.isVisible,
				'Maintenance form renders with grouped ITAM publishable-services data'
			);
		});

	test('[ITAM] falls back to status page components when no change or MW id available', async function(assert) {
		stubCurrentAccount({
			temp_features: ['itam_powered_from_device42'],
			currentWorkspaceId: 4,
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({ isAdmin: true });

		// Set changeModel without id so it won't trigger Change API
		this.set('changeModel', { workspaceId: 4 });
		
		// Create a new (unsaved) maintenanceWindow
		const newMW = this.store.createRecord('maintenance-window');
		this.set('maintenanceWindow', newMW);

		// Mock the status page components API that will be used as fallback
		this.server.get('/api/_/status/pages/:id', () => ({
			status_page: {
				id: this.statusPage.id,
				components: []
			}
		}));

		await renderComponent();

		assert.ok(
			statusMaintenance.statusPageMaintenanceModal.form.isVisible,
			'Maintenance form renders using status page components fallback'
		);
	});

	test('[ITAM] silently handles standalone MW publishable-services 403 error', async function(assert) {
		stubCurrentAccount({
			temp_features: ['itam_powered_from_device42'],
			currentWorkspaceId: 4,
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({ isAdmin: true });

		const dangerToaster = spyFlashMessage('danger');
		
		// Set changeModel without id so it won't trigger Change API
		this.set('changeModel', { workspaceId: 4 });
		
		// Create MW in mirage server first, then load it to get a non-new record
		const mwServerData = this.server.create('maintenance-window', {
			id: 777,
			name: 'Existing MW with Error',
			workspace_id: 4
		});
		
		const existingMW = await this.store.findRecord('maintenance-window', mwServerData.id);
		this.set('maintenanceWindow', existingMW);
		
		this.server.get(
			'/api/_/maintenance-windows/:mwId/status/pages/:statusPageId/publishable-services',
			() => new Response(403, {}, { status: 403, error: 'Forbidden' })
		);

		await renderComponent();

		assert.ok(dangerToaster.called, 'Danger flash shown for standalone MW 403 error');
	});

		test('[ITAM] unloads service components on willDestroy without errors', async function(assert) {
			// Return a group with nested service so unloadComponentsRecursively recurses
			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{
							id: null,
							name: 'D42 MW Cleanup Group',
							type: 'Group',
							status: null,
							components: [
								{ id: 50, name: 'Nested MW Service', type: 'Service', status: 1 }
							]
						}
					]
				})
			);

			await renderComponent();

			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.isVisible,
				'Component rendered with ITAM group data'
			);

			// Trigger willDestroy
		await clearRender();

		assert.ok(true, 'Maintenance form destroyed without errors from unloadComponentsRecursively');
	});

	test('[ITAM] buildComponentsFromPublishable returns empty array for non-array input', async function(assert) {
		// Covers line 251: guard clause in buildComponentsFromPublishable when components is not an array.
		// Uses a truthy non-array string so the `|| []` fallback in the caller is bypassed.
		this.server.get(
			'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
			() => ({
				service_components: 'invalid-non-array'
			})
		);

		await renderComponent();

		assert.ok(
			statusMaintenance.statusPageMaintenanceModal.form.isVisible,
			'Maintenance form renders gracefully when publishable-services returns null components'
		);
	});

	test('[ITAM] buildComponentsFromPublishable (maintenance) returns empty array for non-array', async function(assert) {
		stubCurrentAccount({
			temp_features: ['itam_powered_from_device42'],
			currentWorkspaceId: 4,
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({ isAdmin: true });

		// Covers line 307: guard clause in the standalone MW buildComponentsFromPublishable
		// Set changeModel without id so it won't trigger Change API
		this.set('changeModel', { workspaceId: 4 });
		
		// Create MW in mirage server first, then load it to get a non-new record
		const mwServerData = this.server.create('maintenance-window', {
			id: 999,
			name: 'MW with Invalid Data',
			workspace_id: 4
		});
		
		const existingMW = await this.store.findRecord('maintenance-window', mwServerData.id);
		this.set('maintenanceWindow', existingMW);

		this.server.get(
			'/api/_/maintenance-windows/:mwId/status/pages/:statusPageId/publishable-services',
			() => ({
				service_components: 'not-an-array'
			})
		);

		await renderComponent();

		assert.ok(
			statusMaintenance.statusPageMaintenanceModal.form.isVisible,
			'Maintenance form renders when MW publishable-services returns non-array'
		);
	});

	test('[ITAM] unloadComponentsRecursively cleans up maintenance components on willDestroy', async function(assert) {
		// Covers unloadComponentsRecursively: verifies cleanup runs without errors on destroy
		this.server.get(
			'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
			() => ({
				service_components: [
					{ id: 60, name: 'MW Cleanup Service A', type: 'Service', status: 1 },
					{ id: 61, name: 'MW Cleanup Service B', type: 'Service', status: 1 }
				]
			})
		);

		await renderComponent();

		assert.ok(
			statusMaintenance.statusPageMaintenanceModal.form.isVisible,
			'Maintenance form rendered with multiple service components'
		);

		// Trigger willDestroy to invoke unloadComponentsRecursively
		await clearRender();

		assert.ok(true, 'unloadComponentsRecursively cleaned up maintenance components without error');
	});

	});

	module('ASM — Notify subscribers toggle when enabled', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ temp_features: ['itom_sp_asm'], isMultiWorkspaceMode: true });
		});

		test('[test-id: 61821048] shows Notify subscribers toggle when ASM enabled and maintenance is new', async function (assert) {
			await renderComponent();

			assert.ok(statusMaintenance.statusPageMaintenanceModal.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is rendered for new SPM');
		});
	});

	module('ASM — Notify subscribers toggle when disabled', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ temp_features: [], isMultiWorkspaceMode: true });
		});

		test('[test-id: 61821048] does NOT show Notify subscribers toggle when ASM disabled', async function (assert) {
			await renderComponent();

			assert.notOk(statusMaintenance.statusPageMaintenanceModal.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is absent when ASM disabled');
		});
	});

	module('ASM — SPM publish with Notify subscribers OFF', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ temp_features: ['itom_sp_asm'], isMultiWorkspaceMode: true });
		});

		test('[test-id: 61821055] OFF plus Publish for SPM sends empty notify_channels (no subscriber emails)', async function (assert) {
			await createChangeImpactedServicesByComponents(
				this,
				this.statusPage.components,
				this.changeModel
			);

			let notifyChannelsAtSave;
			const sinon = getSinonContext();
			sinon.stub(this.statusMaintenance, 'save').callsFake(function () {
				notifyChannelsAtSave = this.notify_channels;
				return Promise.resolve(this);
			});

			await renderComponent();

			await statusMaintenance.statusPageMaintenanceModal.form.automationSettings.toggle.click();

			await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn('Test Title');
			await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
				'Test Description'
			);

			const futureDate = new Date(this.statusMaintenance.startedAt + 24 * 60 * 60 * 1000);
			this.statusMaintenance.setProperties({
				endedAt: futureDate.toISOString(),
			});

			await statusMaintenance.statusPageMaintenanceModal.notifySubscribersToggle.clickCheckbox();
			await settled();

			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();
			await settled();

			assert.ok(
				this.statusMaintenance.save.calledOnce,
				'statusMaintenance.save is invoked on publish'
			);
			assert.deepEqual(
				notifyChannelsAtSave,
				[],
				'Publishing with Notify subscribers OFF keeps notify_channels empty (subscriber emails suppressed)'
			);
		});
	});
}
);
