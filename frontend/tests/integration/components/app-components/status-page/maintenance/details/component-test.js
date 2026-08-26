import { module, skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, waitFor } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';
import { create } from 'ember-cli-page-object';
import { setProperties } from '@ember/object';
import { A } from '@ember/array';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import TimeUtil from 'freshservice/utils/time-util';
import {
	getStatusMaintenanceData,
	createStatusMaintenanceImpactedServices
} from 'freshservice/tests/integration/helpers/status-page/maintenance';
import moment from 'moment';
import maintenancePageObject from 'freshservice/tests/pages/components/app-components/status-page/maintenance/details/details';
import statusMaintenance from 'freshservice/tests/pages/components/app-components/status-page/maintenance/form';
import statusMaintenanceModal from 'freshservice/tests/pages/components/app-components/status-page/maintenance/modals';
import {
	createUpdates
} from 'freshservice/tests/integration/helpers/status-page/update';
import { getServicesByGroups } from 'freshservice/tests/integration/helpers/status-page';
import updateForm from 'freshservice/tests/pages/components/app-components/status-page/updates/form';

const TEST_USER = {
	scoped_privileges: {
		0: ['upsert_status_page_maintenances', 'delete_status_page_maintenances'],
		1: [],
		2: [],
		3: [],
	},
	privileges: ['upsert_status_page_maintenances', 'delete_status_page_maintenances']
};
const maintenance = create(maintenancePageObject);
const maintenanceUpdatesForm = create(updateForm);

module(
	'Integration | Component | app-components/status-page/maintenance/details',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks, {
			fs: {
				common: {
					ungrouped: "Ungrouped"
				}
			}
		});

		let sinon;

		hooks.beforeEach(async function () {
			sinon = getSinonContext();
			stubCurrentUser(TEST_USER);

			this.store = this.owner.lookup('service:store');
			this.moment = this.owner.lookup('service:moment');

			const { statusPage, maintenanceWindow, statusMaintenance, changeModel } =
				await getStatusMaintenanceData.call(this, {
					isNewStatusMaintenance: false,
				});

			const statusMaintenanceUpdate = this.store.createRecord('status-update', {
				postedOn: moment().startOf('minute').toDate(),
			});

			setProperties(this, {
				statusPage: statusPage,
				maintenanceWindow: maintenanceWindow,
				statusMaintenance: statusMaintenance,
				changeModel: changeModel,
				onScheduledMaintenanceDeleted: sinon.spy(),
				isScheduleMaintenanceDetailsModalOpen: sinon.spy(),
				onScheduleMaintenanceUpdateFormCreated: sinon.spy(),
				closeScheduleMaintenanceForm: sinon.spy(),
				reloadData: sinon.spy(),
				deleteStatusMaintenanceUpdate: sinon.spy(),
				setReloadData: sinon.spy(),
				showUpdateForm: sinon.spy(),
				statusMaintenanceUpdate: statusMaintenanceUpdate,
				onScheduleMaintenanceSaved: sinon.spy(),
				fromChangePage: true,
				defaultFieldsWithCustomLabel: { change_window: "custom label"}
			});
			// const createRecordStub = sinon.stub(this.store, 'createRecord');
			// const statusUpdateModel = { save: sinon.stub().resolves() };
			// createRecordStub.returns(statusUpdateModel);
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
						<AppComponents::StatusPage::Maintenance::Details
								@statusPage = {{this.statusPage}}
								@maintenanceWindow = {{this.maintenanceWindow}}
								@statusMaintenance = {{this.statusMaintenance}}
								@fromChangePage={{this.fromChangePage}}
								@changeModel = {{this.changeModel}}
								@onScheduledMaintenanceDeleted = {{this.onScheduledMaintenanceDeleted}}
								@statusUpdateModel={{this.statusMaintenanceUpdate}}
								@isMaintenanceDetailsShown = {{this.isScheduleMaintenanceDetailsModalOpen}}
								@onScheduleMaintenanceUpdateFormCreated = {{this.onScheduleMaintenanceUpdateFormCreated}}
								@closeScheduleMaintenanceForm={{this.closeScheduleMaintenanceForm}}
								@reloadData = {{this.reloadData}}
								@setReloadData={{this.setReloadData}}
								@showUpdateForm = {{this.showUpdateForm}}
								@onScheduleMaintenanceSaved={{this.onScheduleMaintenanceSaved}}
								@defaultFieldsWithCustomLabel = {{this.defaultFieldsWithCustomLabel}}
						/>
			`);
		}

		async function clickDelete() {
			await maintenance.statusMaintenanceDetailsModal.moreBtn.click();
			await maintenance.statusMaintenanceDetailsModal.deleteBtn.click();
		}

		async function deleteUpdate() {
			const maintenanceUpdate = maintenance.statusMaintenanceDetailsModal.updateList.items.objectAt(1)
			await maintenanceUpdate.hoverOnMaintenanceUpdate();
			await maintenanceUpdate.actionsDropdown.trigger.click();
			await maintenanceUpdate.actionsDropdown.delete.click();
			await maintenance.statusMaintenanceDetailsModal.updateList.deleteConfirmation.confirmBtn.click();
		}

		test('it should render maintenance duration and show the impacted services', async function (assert) {
			assert.expect(9);
			await createStatusMaintenanceImpactedServices(this.statusPage.components, this.statusMaintenance);
			const impactedServicesByGroups = getServicesByGroups(this.statusMaintenance.impactedServices);
			const startDate = TimeUtil.formatDate(
				this.statusMaintenance.startedAt,
				'MMM D, YYYY, h:mm A',
				this.moment
			);
			const endDate = TimeUtil.formatDate(
				this.statusMaintenance.endedAt,
				'MMM D, YYYY, h:mm A',
				this.moment
			);
			const expectedText = startDate + ' ' + t('fs.status_page.schedule_maintenance.to') + ' ' + endDate;

			await renderComponent();
			assert.equal(
				maintenance.statusMaintenanceDetailsModal.maintenanceDuration.text,
				expectedText,
				'Status maintenance duration is matched with expected duration'
			);
			assert.equal(
				maintenance.statusMaintenanceDetailsModal.impactedServices.impactedServicesSection.title.text,
				t('fs.tickets.tabs.impacted_services')
			);
			// Checking service name in a group
			assert.equal(maintenance.statusMaintenanceDetailsModal.impactedServices.impactedServicesSection.groups.objectAt(0).services.objectAt(0).text,
				impactedServicesByGroups[0].services[0].name
			);
			// Checking service group name
			assert.equal(maintenance.statusMaintenanceDetailsModal.impactedServices.impactedServicesSection.groupName.objectAt(0).text,
				impactedServicesByGroups[0].groupName
			);
			await maintenance.statusMaintenanceDetailsModal.impactedServices.impactedServicesSection.viewMoreToggle.click();
			assert.equal(maintenance.statusMaintenanceDetailsModal.impactedServices.impactedServicesSection.groupName.length,
				impactedServicesByGroups.length
			);
			// Checking all services inside all groups.
			maintenance.statusMaintenanceDetailsModal.impactedServices.impactedServicesSection.groups.forEach(
				(serviceGroup, index) => {
					assert.equal(
						serviceGroup.services.length,
						impactedServicesByGroups[index].services.length
					);
				}
			);
			assert.equal(maintenance.statusMaintenanceDetailsModal.impactedServices.impactedServicesSection.viewMoreToggle.text,
				t('fs.common.view_less')
			);
		});

		test('it should render maintenance details from maintenance window page', async function (assert) {
			const startDate = TimeUtil.formatDate(
				this.statusMaintenance.startedAt,
				'MMM D, YYYY, h:mm A',
				this.moment
			);
			const endDate = TimeUtil.formatDate(
				this.statusMaintenance.endedAt,
				'MMM D, YYYY, h:mm A',
				this.moment
			);
			const expectedText = startDate + ' ' + t('fs.status_page.schedule_maintenance.to') + ' ' + endDate;
			this.fromChangePage = false;
			await renderComponent();
			assert.equal(
				maintenance.statusMaintenanceDetailsModal.maintenanceDuration.text,
				expectedText,
				'Status maintenance duration is matched with expected duration'
			);
		});

		test('it should not render more action button and post updates button as user do not have privilege, and should not render impacted services', async function (assert) {
			const TEST_USER = {
				scoped_privileges: { 0: [] },
				privileges: [],
			};
			stubCurrentUser(TEST_USER);

			await renderComponent();
			assert.notOk(
				maintenance.statusMaintenanceDetailsModal.moreBtn.isPresent,
				'Maintenance more action button is not present'
			);
			assert.notOk(
				maintenance.statusMaintenanceDetailsModal.timelineList.emptyMsg.button.isPresent,
				'Maintenance add update button is not present'
			);
			assert.notOk(
				maintenance.statusMaintenanceDetailsModal.impactedServices.impactedServicesSection.isVisible,
				'impacted-services pills-list section is not visible'
			);
		});

		test('it should be able to edit status maintenance', async function (assert) {
			const updatedText = 'Test SM';
			const futureDate = new Date(Date.now());
			this.statusMaintenance.setProperties({
				endedAt: futureDate.toISOString(),
			});

			await renderComponent();
			const smName = maintenance.statusMaintenanceDetailsModal.maintenanceTitle.text;
			await maintenance.statusMaintenanceDetailsModal.moreBtn.click();
			await maintenance.statusMaintenanceDetailsModal.editBtn.click();
			await statusMaintenance.statusPageMaintenanceModal.form.title.inputField.fillIn(
				updatedText
			);
			await statusMaintenance.statusPageMaintenanceModal.form.description.textareaField.fillIn(
				updatedText
			);
			await statusMaintenance.statusPageMaintenanceModal.submitButton.click();

			assert.ok(this.onScheduleMaintenanceSaved.calledOnce);
			assert.notEqual(
				maintenance.statusMaintenanceDetailsModal.maintenanceTitle.text,
				smName,
				'SM name is updated successfully'
			);
			assert.equal(
				maintenance.statusMaintenanceDetailsModal.maintenanceTitle.text,
				updatedText,
				'SM name is reflecting in the details page'
			);
		});

		test('it should be able to click cancel button while editing status maintenance form', async function (assert) {
			await renderComponent();
			await maintenance.statusMaintenanceDetailsModal.moreBtn.click();
			await maintenance.statusMaintenanceDetailsModal.editBtn.click();
			assert.ok(
				statusMaintenance.statusPageMaintenanceModal.form.isVisible,
				'Status Maintenance Edit Form is open'
			);
			await statusMaintenance.statusPageMaintenanceModal.cancelButton.click();
			await settled();
			assert.ok(this.closeScheduleMaintenanceForm.calledOnce);
		});

		test('it should be able to click delete and cancel button while deleting the maintenance', async function (assert) {
			const successFlash = spyFlashMessage('success');
			const exceptedSuccessText = t(
				'fs.status_page.schedule_maintenance.delete.success'
			);

			await renderComponent();

			// While deleting the status maintenance, if canceled, the delete confirmation box will be closed.
			await clickDelete();
			await maintenance.statusMaintenanceDetailsModal.updateList.deleteConfirmation.cancelBtn.click();
			assert.notOk(maintenance.statusMaintenanceDetailsModal.updateList.deleteConfirmation.cancelBtn.isPresent,
				'Delete confirmation model closed'
			);

			// Deleting the status maintenance.
			await clickDelete();
			await maintenance.statusMaintenanceDetailsModal.updateList.deleteConfirmation.confirmBtn.click();

			await settled();
			assert.ok(
				successFlash.calledOnceWithExactly(exceptedSuccessText),
				'Delete Success Flash message shown'
			);
		});

		test('it should throw error when deleting the status maintenance', async function (assert) {
			this.server.internalServerError = true;
			const dangerFlash = spyFlashMessage('danger');
			const exceptedDangerText = t('fs.errors.something_went_wrong');

			await renderComponent();
			await clickDelete();
			await maintenance.statusMaintenanceDetailsModal.updateList.deleteConfirmation.confirmBtn.click();
			await settled();
			assert.ok(
				dangerFlash.calledOnceWithExactly(exceptedDangerText),
				'Delete Failed Flash message shown'
			);
		});

		module('status maintenance updates', function() {
			test('it should render empty state for updates when updates are not present', async function (assert) {
				await renderComponent();
				assert.equal(
					maintenance.statusMaintenanceDetailsModal.updateList.title,
					t('fs.status_page.tickets.widget.update.update_title'),
					'Empty state maintenance updates label is present'
				);
				assert.equal(
					maintenance.statusMaintenanceDetailsModal.timelineList.emptyMsg.button.text,
					t('fs.status_page.tickets.widget.add_update'),
					'Maintenance post update button is present'
				);
				await maintenance.statusMaintenanceDetailsModal.timelineList.emptyMsg.button.click();
				assert.ok(this.showUpdateForm.calledOnce);
			});

			test('it should edit status maintenance update', async function (assert) {
				createUpdates.call(this, 2, this.statusMaintenance.id, { type: 2 });
				const successFlash = spyFlashMessage('success');
				const exceptedSuccessText = this.intl.t('fs.status_page.tickets.widget.update.new_update_success');

				const update =  maintenance.statusMaintenanceDetailsModal.updateList.items.objectAt(0);
				await renderComponent();
				await update.hoverOnMaintenanceUpdate();
				await update.actionsDropdown.trigger.click();
				await update.actionsDropdown.edit.click();
				await maintenanceUpdatesForm.inputMessage.textareaField.fillIn('Test update');
				await maintenanceUpdatesForm.submit.click();
				assert.ok(successFlash.calledOnceWithExactly(exceptedSuccessText), 'Post Update Success Flash message shown');
				assert.equal(
					update.message.text,
					'Test update',
					'Update edited successfully'
				);
			});

			skip('it should render list of updates', async function (assert) {
				createUpdates.call(this, 40, this.statusMaintenance.id, { type: 2 });

				await renderComponent();
				assert.equal(
					maintenance.statusMaintenanceDetailsModal.updateList.items.length,
					30,
					'Updates are listed in the details modal'
				);
				await maintenance.statusMaintenanceDetailsModal.scroll.scrollToBottom();
				await settled();
				assert.equal(
					maintenance.statusMaintenanceDetailsModal.updateList.items.length,
					40,
					'After scrolling, page 2 updates listed'
				);
				assert.equal(
					maintenance.statusMaintenanceDetailsModal.updateList.items.objectAt(0).message.text,
					this.statusMaintenance.maintenanceUpdates.content.toArray()[0].message,
					'Update listed with message'
				);
			});

			test('it should throw error while deleting an update of status maintenance', async function (assert) {
				this.server.internalServerError = true;
				createUpdates.call(this, 4, this.statusMaintenance.id, { type: 2 });
				const dangerFlash = spyFlashMessage('danger');
				const exceptedDangerText = t('fs.errors.something_went_wrong');

				await renderComponent();
				await deleteUpdate();
				assert.ok(
					dangerFlash.calledOnceWithExactly(exceptedDangerText),
					'Post Update Failed Flash message shown'
				);
			});

			test('it should be able to delete status maintenance updates', async function (assert) {
				createUpdates.call(this, 4, this.statusMaintenance.id, { type: 2 });
				const successFlash = spyFlashMessage('success');
				const exceptedSuccessText = t(
					'fs.status_page.schedule_maintenance.delete.update_delete_success'
				);

				await renderComponent();
				await deleteUpdate();
				assert.ok(this.setReloadData.calledWith(true));
				assert.ok(
					successFlash.calledOnceWithExactly(exceptedSuccessText),
					'Delete Success Flash message shown'
				);
				assert.notOk(maintenance.statusMaintenanceDetailsModal.updateList.deleteConfirmation.isPresent,
					'Delete confirmation model closed'
				);
			});

			test('it renders both edit and delete', async function (assert) {
				stubCurrentUser({
					privileges: [
						'upsert_status_page_maintenances',
						'delete_status_page_maintenances',
					],
					scoped_privileges: {
						0: [
							'delete_status_page_maintenances',
						],
					},
				});
				createUpdates.call(this, 2, this.statusMaintenance.id, { type: 2 });

				const update =
					maintenance.statusMaintenanceDetailsModal.updateList.items.objectAt(
						0
					);
				await renderComponent();
				await update.hoverOnMaintenanceUpdate();
				await update.actionsDropdown.trigger.click();
				assert.ok(
					update.actionsDropdown.edit.isPresent,
					'Edit action available'
				);
				assert.ok(
					update.actionsDropdown.delete.isPresent,
					'Delete action available'
				);
			});

			test('it renders only edit', async function (assert) {
				stubCurrentUser({
					privileges: ['upsert_status_page_maintenances'],
				});
				createUpdates.call(this, 2, this.statusMaintenance.id, { type: 2 });

				const update =
					maintenance.statusMaintenanceDetailsModal.updateList.items.objectAt(
						0
					);
				await renderComponent();
				await update.hoverOnMaintenanceUpdate();
				await update.actionsDropdown.trigger.click();
				assert.ok(
					update.actionsDropdown.edit.isPresent,
					'Edit action available'
				);
				assert.notOk(
					update.actionsDropdown.delete.isPresent,
					'Delete action not available'
				);
			});
		});

		module('End Maintenance Actions', function () {

			async function setupContextWithFeatureAndStatus(context, { status = 1, skipAutoClose = true } = {}) {
				context.statusMaintenance.set('status', status);
				context.statusMaintenance.set('skipAutoCloseOnEndDate', skipAutoClose);
				const fakeStatuses = A([{ id: 1, name: 'Completed' }, { id: 2, name: 'Investigating' }]);
				const sinon = getSinonContext();
				sinon.stub(context.statusPage, 'maintenancesUpdateStatuses').value(Promise.resolve(fakeStatuses));

				await renderComponent();
			}

			test('shows end maintenance button when status is ongoing', async function (assert) {
				await setupContextWithFeatureAndStatus(this, { status: 1 });

				assert.ok(
					maintenance.statusMaintenanceDetailsModal.endMaintenanceBtn.isPresent,
					'End maintenance button is present'
				);
			});

			test('does not show end maintenance button when status is not ongoing', async function (assert) {
				await setupContextWithFeatureAndStatus(this, { status: 2 });

				assert.notOk(
					maintenance.statusMaintenanceDetailsModal.endMaintenanceBtn.isPresent,
					'End maintenance button is not present'
				);
			});

			test('opens status page in new tab when onOpenStatusPage is called', async function (assert) {
				const windowOpenStub = sinon.stub(window, 'open');
				const maintenanceId = this.statusMaintenance.id;
				const expectedUrl = `${this.statusPage.publicURL}/incidents/${maintenanceId}`;

				await setupContextWithFeatureAndStatus(this);

				assert.ok(maintenance.statusMaintenanceDetailsModal.viewStatusPageBtn.isPresent, 'View on Status Page button is present');

				await maintenance.statusMaintenanceDetailsModal.viewStatusPageBtn.click();

				assert.ok(
					windowOpenStub.calledOnceWithExactly(expectedUrl, '_blank', 'noopener,noreferrer'),
					'Status page opened with correct URL and options'
				);

				windowOpenStub.restore();
			});

			test('does not end maintenance when end date is before start date', async function (assert) {
				const successFlash = spyFlashMessage('success');
				const expectedSuccessText = t('fs.status_page.schedule_maintenance.end.success');

				const futureDate = moment().add(1, 'day').toDate();
				this.statusMaintenance.set('startedAt', futureDate);

				await setupContextWithFeatureAndStatus(this);

				await maintenance.statusMaintenanceDetailsModal.endMaintenanceBtn.click();
				await statusMaintenanceModal.SELECTORS.DETAILS.END_CONFIRMATION.END_BUTTON.click();

				assert.notOk(
					successFlash.calledOnceWithExactly(expectedSuccessText),
					'Success flash message not shown due to validation failure'
				);
			});

			test('shows error message when ending maintenance fails', async function (assert) {
				const dangerFlash = spyFlashMessage('danger');
				const expectedDangerText = t('fs.errors.something_went_wrong');
				const sinon = getSinonContext();

				await setupContextWithFeatureAndStatus(this);

				// Mock the save method to throw an exception to trigger the catch block
				const saveStub = sinon.stub(this.statusMaintenance, 'save').throws(new Error('Network error'));

				await maintenance.statusMaintenanceDetailsModal.endMaintenanceBtn.click();

				assert.ok(
					statusMaintenanceModal.SELECTORS.DETAILS.END_CONFIRMATION.isPresent,
					'End confirmation modal is shown'
				);

				await statusMaintenanceModal.SELECTORS.DETAILS.END_CONFIRMATION.END_BUTTON.click();
				await settled();

				assert.ok(
					saveStub.calledOnce,
					'Save method was called'
				);

				assert.ok(
					dangerFlash.calledOnceWithExactly(expectedDangerText),
					'Error flash message shown when ending maintenance fails'
				);
			});
			test('shows success message when ending maintenance', async function (assert) {
				const successFlash = spyFlashMessage('success');
				const expectedSuccessText = t('fs.status_page.schedule_maintenance.end.success');

				await setupContextWithFeatureAndStatus(this);

				await maintenance.statusMaintenanceDetailsModal.endMaintenanceBtn.click();

				assert.ok(
					statusMaintenanceModal.SELECTORS.DETAILS.END_CONFIRMATION.isPresent,
					'End confirmation modal is shown'
				);

				await statusMaintenanceModal.SELECTORS.DETAILS.END_CONFIRMATION.END_BUTTON.click();
				await settled();

				assert.ok(
					successFlash.calledOnceWithExactly(expectedSuccessText),
					'Success flash message shown when ending maintenance fails'
				);
			});

			test('should handle error when loading status field config fails', async function (assert) {
				const sinon = getSinonContext();
				const errorToaster = spyFlashMessage('danger');
				

				await setupContextWithFeatureAndStatus(this);
				// Override the stub to reject with an error
				const statusPageStub = sinon.stub(this.statusPage, 'maintenancesUpdateStatuses').get(function() {
					return Promise.reject(new Error('API Error'));
				});
				await maintenance.statusMaintenanceDetailsModal.endMaintenanceBtn.click();
				await new Promise(resolve => resolve());
				// Should show error toaster when setIncidentResolveFieldConfig fails
				assert.ok(errorToaster.calledOnce, 'Error toaster should be shown');
				// Restore the stub
				statusPageStub.restore();
			});
			test('should end maintenance with custom status when statusId is provided', async function (assert) {
				const sinon = getSinonContext();
			
				const createRecordStub = sinon.stub(this.store, 'createRecord');
				const statusUpdateModel = { save: sinon.stub().resolves() };
				createRecordStub.returns(statusUpdateModel);
				
				await setupContextWithFeatureAndStatus(this);

				await maintenance.statusMaintenanceDetailsModal.endMaintenanceBtn.click();
				await waitFor('[data-test-field-name="statusId"]');
				// Select status from dropdown using the same pattern as updates form
				await statusMaintenanceModal.SELECTORS.DETAILS.END_CONFIRMATION.statusId.openDropdown();
				await statusMaintenanceModal.SELECTORS.DETAILS.END_CONFIRMATION.statusId.options[0].click();

				await statusMaintenanceModal.SELECTORS.DETAILS.END_CONFIRMATION.END_BUTTON.click();
				assert.ok(statusUpdateModel.save.calledOnce, 'Should save status update');
			});
		});
	}
);
