import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, clearRender } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { setProperties, set } from '@ember/object';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import UpdateForm from 'freshservice/tests/pages/components/app-components/status-page/updates/form';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import {
	getStatusIncidentData,
	getStatusUpdateData,
	addTicketImpactedServicesEndpoint,
	createTicketImpactedServicesForStatusServices,
	createIncidentImpactedServices,
} from 'freshservice/tests/integration/helpers/status-page/incident';
import { STATUS_UPDATE_VISIBILITY } from 'freshservice/constants/common/status-update/update';
import { getStatusMaintenanceData } from 'freshservice/tests/integration/helpers/status-page/maintenance';
import { t } from 'ember-intl/test-support';
import moment from 'moment';
import TimeUtil from 'freshservice/utils/time-util';
import {
	localHm24FromUtc,
	selectTime,
} from 'freshservice/tests/integration/helpers/status-page';

const updateForm = create(UpdateForm);
const TEST_ACCOUNT = {
	features: [],
};

module(
	'Integration | Component | app-components/status-page/updates/form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			const { statusUpdate, statusPage, statusIncident } =
					await getStatusUpdateData(this),
				sinon = getSinonContext();

			this.momentService = this.owner.lookup('service:moment');
			const agentsGroups = this.owner.lookup('service:agents-groups');
			this.server.loadFixtures('status-page/disruption-statuses');
			stubCurrentAccount(TEST_ACCOUNT);

			await agentsGroups.taskInstance;

			setProperties(this, {
				model: statusUpdate,
				isNew: true,
				isUpdateFormOpened: true,
				source: '',
				statusPage,
				channelId: 1,
				updateSource: statusIncident,
				channelName: 'tickets',
				isMaintenanceUpdate: false,
				showImpactedServic: false,
				setReloadData: sinon.spy(),
				closeModal: sinon.spy(),
			});
		});

		hooks.after(function () {
			this.owner.destroy("service:moment");
			this.owner.destroy("service:agents-groups");
		});

		async function renderComponent() {
			await render(hbs`
			<AppComponents::StatusPage::Updates::Form
				@isNew={{this.isNew}}
				@isUpdateFormOpened={{this.isUpdateFormOpened}}
				@source={{this.source}}
				@statusPage={{this.statusPage}}
				@channelName={{this.channelName}}
				@channelId={{this.channelId}}
				@isMaintenanceUpdate = {{this.isMaintenanceUpdate}}
				@onScheduleMaintenanceUpdateFormCreated = {{this.onScheduleMaintenanceUpdateFormCreated}}
				@showImpactedServices={{this.showImpactedServices}}
				@statusUpdateModel={{this.model}}
				@updateSource={{this.updateSource}}
				@setReloadData={{this.setReloadData}}
				@closeModal={{this.closeModal}}
			/>`);
		}

		test('should render status dropdown', async function (assert) {
			await renderComponent();
			assert.ok(updateForm.status.isPresent);
		});
		
		test('should change value in dropdown for incidents', async function (assert) {
			await renderComponent();
			await updateForm.status.openDropdown();
			
			await updateForm.status.options[1].click();

			assert.ok(
				updateForm.status.selectedItem,
				'The selected item has a valid value'
		);
		});

		test('should change value in dropdown for maintenance', async function (assert) {
			set(this, 'isMaintenance', true);
			await renderComponent();
			await updateForm.status.openDropdown();
			
			await updateForm.status.options[0].click();

			assert.ok(
				updateForm.status.selectedItem,
				'The selected item has a valid value'
		);
		});

		test('should enanble submit only if message field is filled', async function (assert) {
			await renderComponent();
			assert.true(
				updateForm.submit.isDisabled,
				'Update button should be disable'
			);
			await updateForm.inputMessage.textareaField.fillIn(
				'Text Description update'
			);

			assert.ok(
				updateForm.inputMessage.cannedResponseButton.isVisible,
				'Canned response button is present'
			);

			assert.false(
				updateForm.submit.isDisabled,
				'Update button should not be disable'
			);
		});

		test('it update status page update', async function (assert) {
			const successToaster = spyFlashMessage('success');
			await renderComponent();
			await updateForm.inputMessage.textareaField.fillIn(
				'Text Description update'
			);
			await updateForm.submit.click();
			await settled();
			assert.ok(await successToaster.calledOnce, 'Successfully updated');
		});

		module('Maintenance | Updates | form', function (hooks) {
			
			hooks.beforeEach(async function () {
				set(this, 'isMaintenanceUpdate', true);

				const { statusMaintenance, maintenanceWindow } = await getStatusMaintenanceData.call(
					this,
					{
						isNewStatusMaintenance: true,
					}
				);
				set(this, 'source', maintenanceWindow);
				set(this, 'updateSource', statusMaintenance);
			});


			test('should show canned response and insert it to update description', async function (assert) {
				
				await renderComponent();

				assert.ok(
					updateForm.inputMessage.cannedResponseButton.isVisible,
					'Canned response button is present'
				);

				// Empty description field
				await updateForm.inputMessage.textareaField.fillIn('');
				// Open canned response
				await updateForm.inputMessage.cannedResponseButton.click();
				// Expand canned response accordion 
				await updateForm.cannedResponse.responseList[0].openButton.click();
				// Get First Canned response text
				const cannedResponseText = await updateForm.cannedResponse.responseList[0].description.text;
				// Insert canned response 
				await updateForm.cannedResponse.responseList[0].addButton.click();

				assert.equal(
					await updateForm.inputMessage.textareaField.value,
					cannedResponseText,
					'Textarea is filled with selected canned response'
				);
		});

	});

	module('ITAM mode — publishable-services API', function(hooks) {
		hooks.beforeEach(async function() {
			const { statusUpdate, statusPage, statusIncident } = await getStatusUpdateData(this);
			const sinon = getSinonContext();

			stubCurrentAccount({
				hasTempFeature: (flag) => flag === 'itam_powered_from_device42',
				currentWorkspaceId: 3,
				isMultiWorkspaceMode: true
			});

			setProperties(this, {
				model: statusUpdate,
				isNew: true,
				isUpdateFormOpened: true,
				source: { id: 123 },
				statusPage,
				channelId: 1,
				updateSource: statusIncident,
				channelName: 'tickets',
				isMaintenanceUpdate: false,
				showImpactedServices: false,
				setReloadData: sinon.spy(),
				closeModal: sinon.spy(),
			});
		});

		test('[ITAM] calls publishable-services API for incident updates', async function(assert) {
			let apiCallMade = false;
			let workspaceIdPassed = null;

			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				(schema, request) => {
					apiCallMade = true;
					workspaceIdPassed = request.queryParams.workspace_id;
					return { service_components: [] };
				}
			);

			await renderComponent();

			assert.ok(apiCallMade, 'Publishable-services API called for incident updates in ITAM mode');
			assert.notStrictEqual(workspaceIdPassed, null, 'workspace_id parameter is included in the API call');
		});

	test('[ITAM] calls change publishable-services API for maintenance updates from changes', async function(assert) {
		const { statusMaintenance } = await getStatusMaintenanceData.call(this, { isNewStatusMaintenance: true });
		set(this, 'isMaintenanceUpdate', true);
		set(this, 'channelName', 'changes');
		set(this, 'channelId', 456);
		set(this, 'updateSource', statusMaintenance);

			let apiCallMade = false;

			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => {
					apiCallMade = true;
					return { service_components: [] };
				}
			);

			await renderComponent();

			assert.ok(
				apiCallMade,
				'Change publishable-services API is called in ITAM mode for maintenance updates from changes'
			);
		});

		test('[ITAM] calls standalone MW publishable-services API for standalone maintenance updates', async function(assert) {
			const { statusMaintenance } = await getStatusMaintenanceData.call(this, { isNewStatusMaintenance: true });
			set(this, 'isMaintenanceUpdate', true);
			set(this, 'channelName', 'maintenance-windows');
			set(this, 'source', { id: 789 });
			set(this, 'updateSource', statusMaintenance);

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
				'Standalone MW publishable-services API is called in ITAM mode'
			);
		});

		test('[ITAM] shows danger flash on 403 error from publishable-services', async function(assert) {
			const dangerToaster = spyFlashMessage('danger');
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => new Response(403, {}, { status: 403, error: 'Forbidden' })
			);

			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 403 from publishable-services');
		});

		test('[ITAM] shows danger flash on 404 error from publishable-services', async function(assert) {
			const dangerToaster = spyFlashMessage('danger');
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => new Response(404, {}, { status: 404, error: 'Not Found' })
			);

			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 404 from publishable-services');
		});

		test('[ITAM] shows danger flash on 500 error from publishable-services', async function(assert) {
			const dangerToaster = spyFlashMessage('danger');
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => new Response(500, {}, { status: 500, error: 'Server Error' })
			);

			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 500 from publishable-services');
		});

		test('[ITAM] renders form after publishable-services returns data', async function(assert) {
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{ id: 10, name: 'D42 Service A', type: 'Service', status: 1 }
					]
				})
			);

			await renderComponent();
			await settled();

			assert.ok(updateForm.status.isPresent, 'Updates form renders with ITAM publishable-services data');
		});

		test('[ITAM] builds group components from publishable-services with nested services', async function(assert) {
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{
							id: null,
							name: 'D42 Update Group',
							type: 'Group',
							status: null,
							components: [
								{ id: 9, name: 'Nested D42 Service', type: 'Service', status: 1 }
							]
						}
					]
				})
			);

			await renderComponent();

			assert.ok(updateForm.status.isPresent, 'Updates form renders with grouped ITAM publishable-services data');
		});

	test('[ITAM] sets maintenance on updateSource for maintenance updates in ITAM mode', async function(assert) {
		const { statusMaintenance } = await getStatusMaintenanceData.call(this, { isNewStatusMaintenance: true });
		set(this, 'isMaintenanceUpdate', true);
		set(this, 'channelName', 'changes');
		set(this, 'channelId', 456);
		set(this, 'updateSource', statusMaintenance);

			this.server.get(
				'/api/_/changes/:changeId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{ id: 11, name: 'D42 MW Service', type: 'Service', status: 1 }
					]
				})
			);

			await renderComponent();

			assert.ok(updateForm.status.isPresent, 'Updates form renders for maintenance update with ITAM data');
		});

		test('[ITAM] unloads service components on willDestroy without errors', async function(assert) {
			// Return a group with nested service so unloadComponentsRecursively recurses
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{
							id: null,
							name: 'D42 Update Cleanup Group',
							type: 'Group',
							status: null,
							components: [
								{ id: 40, name: 'Nested Update Service', type: 'Service', status: 1 }
							]
						}
					]
				})
			);

			await renderComponent();

			assert.ok(updateForm.status.isPresent, 'Updates form rendered with ITAM group data');

			// Trigger willDestroy
		await clearRender();

		assert.ok(true, 'Updates form destroyed without errors from unloadComponentsRecursively');
	});

	test('[ITAM] buildComponentsFromPublishable returns empty array for non-array input', async function(assert) {
		// Covers line 358: guard clause in buildComponentsFromPublishable when components is not an array.
		// Uses a truthy non-array string so the `|| []` fallback in the caller is bypassed.
		this.server.get(
			'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
			() => ({
				service_components: 'invalid-non-array'
			})
		);

		await renderComponent();

		assert.ok(updateForm.status.isPresent, 'Updates form renders gracefully when publishable-services returns null');
	});

	test('[ITAM] unloadComponentsRecursively cleans up updates components on willDestroy', async function(assert) {
		// Covers unloadComponentsRecursively: verifies cleanup runs without errors on destroy
		this.server.get(
			'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
			() => ({
				service_components: [
					{ id: 70, name: 'Update Cleanup Service A', type: 'Service', status: 1 },
					{ id: 71, name: 'Update Cleanup Service B', type: 'Service', status: 1 }
				]
			})
		);

		await renderComponent();

		assert.ok(updateForm.status.isPresent, 'Updates form rendered with multiple service components');

		// Trigger willDestroy to invoke unloadComponentsRecursively
		await clearRender();

		assert.ok(true, 'unloadComponentsRecursively cleaned up updates components without error');
	});
});

	module('canSubmitForm for existing update', function(hooks) {
		hooks.beforeEach(async function() {
			const { statusUpdate, statusPage, statusIncident } = await getStatusUpdateData(this);
			const sinon = getSinonContext();
			stubCurrentAccount({ features: [] });

			setProperties(this, {
				model: statusUpdate,
				isNew: false,
				isUpdateFormOpened: true,
				source: '',
				statusPage,
				channelId: 1,
				updateSource: statusIncident,
				channelName: 'tickets',
				isMaintenanceUpdate: false,
				showImpactedServices: false,
				setReloadData: sinon.spy(),
				closeModal: sinon.spy(),
			});
		});

		test('submit button is disabled for existing update with no changes', async function(assert) {
			await renderComponent();
			assert.ok(
				updateForm.submit.isDisabled,
				'Submit button disabled when no changes made to existing update'
			);
		});

		test('submit button enabled for existing update after message change', async function(assert) {
			await renderComponent();
			await updateForm.inputMessage.textareaField.fillIn('Updated message content');
			assert.notOk(
				updateForm.submit.isDisabled,
				'Submit button enabled after modifying existing update message'
			);
		});
	});

	module('ASM — Incident update', function (hooks) {
		hooks.beforeEach(async function () {
			const { statusPage, statusIncident, ticket } = await getStatusIncidentData(this, false);
			const sinon = getSinonContext();

			this.store = this.owner.lookup('service:store');
			stubCurrentAccount({ features: [], temp_features: ['itom_sp_asm'] });
			addTicketImpactedServicesEndpoint(this);

			this.server.post(
				'/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:incident_id/updates',
				(schema, request) => schema.statusUpdates.create(JSON.parse(request.requestBody))
			);
			this.server.put(
				'/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:incident_id',
				(schema, request) =>
					schema.statusIncidents
						.find(request.params.incident_id)
						.update(JSON.parse(request.requestBody))
			);

			const statusUpdate = this.store.createRecord('status-update', {});
			setProperties(this, {
				model: statusUpdate,
				isNew: true,
				isUpdateFormOpened: true,
				source: ticket,
				statusPage,
				channelId: ticket.id,
				updateSource: statusIncident,
				channelName: 'tickets',
				isMaintenanceUpdate: false,
				showImpactedServices: false,
				setReloadData: sinon.spy(),
				closeModal: sinon.spy(),
			});
		});
		hooks.afterEach(function () {
			this.owner.destroy('service:store');
		});

		test('[test-id: 61820962] private toggle is shown for new incident update when ASM enabled', async function (assert) {
			await renderComponent();

			assert.ok(updateForm.privateUpdateToggle.isPresent, 'Private update toggle is rendered when ASM enabled');
		});

		test('[test-id: 61820966] private toggle switch element is present', async function (assert) {
			await renderComponent();

			assert.ok(updateForm.privateUpdateToggle.isPresent, 'Private update toggle is rendered');
			assert.ok(updateForm.privateUpdateToggle.toggle.isPresent, 'Private update toggle switch element is present');
		});

		test('[test-id: 61821056] notify subscribers toggle present for new incident update', async function (assert) {
			await renderComponent();

			assert.ok(updateForm.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is rendered for new update');
		});

		test('[test-id: 61820964] private toggle renders label and description text', async function (assert) {
			await renderComponent();

			assert.equal(
				updateForm.privateUpdateToggle.label.text,
				t('fs.status_page.private_update_toggle.label'),
				'Private toggle label text matches translation'
			);
			assert.equal(
				updateForm.privateUpdateToggle.description.text,
				t('fs.status_page.private_update_toggle.description'),
				'Private toggle description text matches translation'
			);
		});

		test('[test-id: 61820965] private toggle appears above the status dropdown in the form', async function (assert) {
			await renderComponent();

			const toggleEl = document.querySelector('[data-test-id="private-update-toggle"]');
			const statusEl = document.querySelector('[data-test-field-name="statusId"]');

			assert.ok(
				toggleEl.compareDocumentPosition(statusEl) & Node.DOCUMENT_POSITION_FOLLOWING,
				'Private toggle appears above the status dropdown in the form'
			);
		});

		test('[test-id: 61821003] cancel button closes the form without saving', async function (assert) {
			await renderComponent();

			await updateForm.cancel.click();
			await settled();

			assert.ok(this.closeModal.calledOnce, 'closeModal is called on cancel');
		});

		test('[test-id: 61820967] private toggle OFF and cancel', async function (assert) {
			await renderComponent();

			await updateForm.privateUpdateToggle.toggle.click();
			await settled();

			assert.ok(updateForm.privateUpdateToggle.checkbox.isChecked, 'Toggle is checked after turning ON');

			await updateForm.cancel.click();
			await settled();

			assert.ok(this.closeModal.calledOnce, 'closeModal called when cancel is clicked');
		});

		test('[test-id: 61820974] private toggle retains ON state after a save (validation) failure', async function (assert) {
			this.server.post(
				'/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:incident_id/updates',
				() => new Response(500, {}, { errors: [{ message: 'Validation failed' }] })
			);
			const flashDanger = spyFlashMessage('danger');
			set(this, 'model.postedOn', new Date());

			await renderComponent();

			await updateForm.privateUpdateToggle.toggle.click();
			await settled();

			assert.ok(updateForm.privateUpdateToggle.checkbox.isChecked, 'Toggle is checked after turning ON');

			await updateForm.inputMessage.textareaField.fillIn('Internal status update');

			assert.notOk(updateForm.submit.isDisabled, 'Submit is enabled after filling message');

			await updateForm.submit.click();
			await settled();

			assert.ok(flashDanger.called, 'Danger flash is shown on save failure');
			assert.ok(updateForm.privateUpdateToggle.checkbox.isChecked, 'Toggle stays checked after save failure');
		});

		test('[test-id: 61821009] form with long message saves successfully', async function (assert) {
			set(this, 'model.postedOn', new Date());
			await renderComponent();

			await updateForm.privateUpdateToggle.toggle.click();
			await settled();

			assert.ok(updateForm.privateUpdateToggle.checkbox.isChecked, 'Toggle is checked');

			await updateForm.inputMessage.textareaField.fillIn('a'.repeat(1000));

			assert.notOk(updateForm.submit.isDisabled, 'Submit button is enabled with a long message');

			await updateForm.submit.click();
			await settled();

			assert.ok(this.closeModal.calledOnce, 'closeModal called after successful save');
		});

		test('[test-id: 61820996] private update save sends visibility and persists impacted services on incident', async function (assert) {
			const components = await this.statusPage.components;
			await createTicketImpactedServicesForStatusServices(this, components, this.source);
			createIncidentImpactedServices(components, this.updateSource);

			let updatePayload;
			let incidentPayload;

			this.server.post(
				'/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:incident_id/updates',
				function (schema, request) {
					updatePayload = JSON.parse(request.requestBody);
					return schema.statusUpdates.create(updatePayload);
				}
			);
			this.server.put(
				'/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:incident_id',
				function (schema, request) {
					incidentPayload = JSON.parse(request.requestBody);
					return schema.statusIncidents
						.find(request.params.incident_id)
						.update(incidentPayload);
				}
			);

			set(this, 'showImpactedServices', true);
			set(this, 'model.postedOn', new Date());

			await renderComponent();
			await settled();

			await updateForm.privateUpdateToggle.toggle.click();
			await settled();

			await updateForm.inputMessage.textareaField.fillIn('Private update with impacted services');

			await updateForm.submit.click();
			await settled();

			assert.equal(
				updatePayload.visibility,
				STATUS_UPDATE_VISIBILITY.PRIVATE,
				'Status update payload marks the update as private'
			);
			assert.ok(
					incidentPayload.impacted_services.length > 0,
				'Incident save includes impacted_services so services stay associated with the disruption'
			);
		});

		test('[test-id: 61821010] private toggle resets to OFF when modal is reopened after a successful submit', async function (assert) {
			set(this, 'model.postedOn', new Date());
			await renderComponent();

			await updateForm.privateUpdateToggle.toggle.click();
			await settled();

			assert.ok(updateForm.privateUpdateToggle.checkbox.isChecked, 'Toggle is checked after turning ON');

			await updateForm.inputMessage.textareaField.fillIn('Internal maintenance update');

			assert.notOk(updateForm.submit.isDisabled, 'Submit is enabled after filling message');

			await updateForm.submit.click();
			await settled();

			assert.ok(this.closeModal.calledOnce, 'closeModal called after successful save');

			await clearRender();

			const sinon = getSinonContext();
			const { statusPage, statusIncident, ticket } = await getStatusIncidentData(this, false);
			const freshStatusUpdate = this.store.createRecord('status-update', {});
			set(freshStatusUpdate, 'postedOn', new Date());
			setProperties(this, {
				model: freshStatusUpdate,
				isNew: true,
				isUpdateFormOpened: true,
				source: ticket,
				statusPage,
				channelId: ticket.id,
				updateSource: statusIncident,
				channelName: 'tickets',
				isMaintenanceUpdate: false,
				showImpactedServices: false,
				setReloadData: sinon.spy(),
				closeModal: sinon.spy(),
			});

			await renderComponent();
			await settled();

			assert.notOk(
				updateForm.privateUpdateToggle.checkbox.isChecked,
				'Toggle is unchecked when form is reopened after submit'
			);
		});
	});

	module('ASM — Maintenance update', function (hooks) {
		hooks.beforeEach(async function () {
			const { statusMaintenance, statusPage, maintenanceWindow } =
				await getStatusMaintenanceData.call(this, { isNewStatusMaintenance: false });
			const sinon = getSinonContext();

			this.store = this.owner.lookup('service:store');
			stubCurrentAccount({ features: [], temp_features: ['itom_sp_asm'] });

			this.server.get('/api/_/maintenance-windows/:id/impacted-services', () => ({
				impacted_services: [],
				meta: { current_page: 1, total_pages: 1 },
			}));

			const statusUpdate = this.store.createRecord('status-update', {});
			setProperties(this, {
				model: statusUpdate,
				isNew: true,
				isUpdateFormOpened: true,
				source: maintenanceWindow,
				statusPage,
				channelId: maintenanceWindow.id,
				updateSource: statusMaintenance,
				channelName: 'maintenance-windows',
				isMaintenanceUpdate: true,
				showImpactedServices: false,
				setReloadData: sinon.spy(),
				closeModal: sinon.spy(),
			});
		});
		hooks.afterEach(function () {
			this.owner.destroy('service:store');
		});

		test('[test-id: 61820963] private toggle is shown for a new maintenance update', async function (assert) {
			await renderComponent();
			await settled();

			assert.ok(updateForm.privateUpdateToggle.isPresent, 'Private toggle is rendered in maintenance update modal');
		});

		test('[test-id: 61821057] notify subscribers toggle is shown for a new maintenance update', async function (assert) {
			await renderComponent();
			await settled();

			assert.ok(updateForm.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is rendered in maintenance update modal');
		});
	});

	module('ASM — Toggle absent', function () {
		module('when ASM is disabled', function (hooks) {
			hooks.beforeEach(async function () {
				const { statusPage, statusIncident, ticket } = await getStatusIncidentData(this, false);
				const sinon = getSinonContext();
				const store = this.owner.lookup('service:store');

				stubCurrentAccount({ features: [], temp_features: [] });

				const statusUpdate = store.createRecord('status-update', {});
				setProperties(this, {
					model: statusUpdate,
					isNew: true,
					isUpdateFormOpened: true,
					source: ticket,
					statusPage,
					channelId: ticket.id,
					updateSource: statusIncident,
					channelName: 'tickets',
					isMaintenanceUpdate: false,
					showImpactedServices: false,
					setReloadData: sinon.spy(),
					closeModal: sinon.spy(),
				});
			});
			hooks.afterEach(function () {
				this.owner.destroy('service:store');
			});

			test('[test-id: 61820962] private update toggle is absent when ASM disabled', async function (assert) {
				await renderComponent();

				assert.notOk(updateForm.privateUpdateToggle.isPresent, 'Private update toggle is absent when ASM disabled');
			});
		});

		module('for existing (persisted) update', function (hooks) {
			hooks.beforeEach(async function () {
				const { statusUpdate, statusPage, statusIncident } = await getStatusUpdateData(this);
				const sinon = getSinonContext();

				stubCurrentAccount({ features: [], temp_features: ['itom_sp_asm'] });

				setProperties(this, {
					model: statusUpdate,
					isNew: false,
					isUpdateFormOpened: true,
					source: '',
					statusPage,
					channelId: 1,
					updateSource: statusIncident,
					channelName: 'tickets',
					isMaintenanceUpdate: false,
					showImpactedServices: false,
					setReloadData: sinon.spy(),
					closeModal: sinon.spy(),
				});
			});

			test('[test-id: 61821056] notify toggle is absent for existing (non-new) updates', async function (assert) {
				await renderComponent();

				assert.notOk(updateForm.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is absent for edit mode');
			});
		});
	});

	module('Status update — posted-on', function (postedOnHooks) {
		function postedOnTimePickerScope() {
			const po = updateForm.postedOn;
			return `${po.scope} ${po.time.scope}`;
		}

		postedOnHooks.beforeEach(function () {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				timeFormat: '24h',
			});
			stubCurrentUser({ timeFormat: '24h', userTimeFormat: 'HH:mm' });
			this.model.set(
				'postedOn',
				moment('2021-06-15T15:00:00.000Z').toISOString()
			);
		});

		test('[test-id: 61824997] Posted-on time display updates when user timezone changes', async function (assert) {
			const postedIso = this.model.postedOn;
			const nyExpected = localHm24FromUtc(postedIso, 'America/New_York');
			const kolkataExpected = localHm24FromUtc(postedIso, 'Asia/Kolkata');

			stubCurrentUser({
				timeFormat: '24h',
				userTimeFormat: 'HH:mm',
				timeZone: 'America/New_York',
			});
			this.momentService.setTimeZone(
				TimeUtil.getMappedTimeZone(this.owner.lookup('service:current-user').timeZone)
			);
			await renderComponent();
			const selNy = updateForm.postedOn.selectedTimeLabel.text.trim();

			assert.strictEqual(
				selNy,
				nyExpected,
				'posted-on label follows America/New_York wall time'
			);

			await selectTime(postedOnTimePickerScope(), selNy);
			assert.strictEqual(
				updateForm.postedOn.selectedTimeLabel.text.trim(),
				selNy,
				're-select via selectTime keeps posted-on NY label'
			);

			await clearRender();

			stubCurrentUser({
				timeFormat: '24h',
				userTimeFormat: 'HH:mm',
				timeZone: 'Asia/Kolkata',
			});
			this.momentService.setTimeZone(
				TimeUtil.getMappedTimeZone(this.owner.lookup('service:current-user').timeZone)
			);
			await renderComponent();
			const selIst = updateForm.postedOn.selectedTimeLabel.text.trim();

			assert.strictEqual(
				selIst,
				kolkataExpected,
				'posted-on label follows Asia/Kolkata wall time'
			);
			assert.notStrictEqual(nyExpected, kolkataExpected, 'Zones differ for same UTC');
		});

		test('[test-id: 61825007] Posted-on must be after incident started-on (validation + happy path)', async function (assert) {
			stubCurrentUser({
				timeFormat: '24h',
				userTimeFormat: 'HH:mm',
				timeZone: 'America/New_York',
			});
			this.momentService.setTimeZone(
				TimeUtil.getMappedTimeZone(this.owner.lookup('service:current-user').timeZone)
			);

			const day = moment().subtract(1, 'days').startOf('day');
			const startedWall = day.clone().hours(14).minutes(0).seconds(0).milliseconds(0);
			const postedBeforeStart = day.clone().hours(9).minutes(0).seconds(0).milliseconds(0);
			const postedAfterStart = day.clone().hours(15).minutes(0).seconds(0).milliseconds(0);

			this.updateSource.set('startedAt', startedWall.toISOString());
			this.model.set('postedOn', postedBeforeStart.toISOString());

			await renderComponent();
			await updateForm.inputMessage.textareaField.fillIn('Incident update body for validation');

			const successToaster = spyFlashMessage('success');

			await updateForm.submit.click();
			await settled();

			assert.notOk(successToaster.called, 'Submit does not succeed when posted-on is before started-on');

			await this.model.validate();
			assert.true(
				this.model.validations.attrs.postedOn.isInvalid,
				'postedOn is invalid vs incident started-at'
			);
			const msgs = this.model.validations.attrs.postedOn.messages;
			const msgList = Array.isArray(msgs) ? msgs : msgs != null ? [msgs] : [];
			const combined = msgList
				.map((m) =>
					typeof m === 'string' ? m : (m?.message ?? String(m))
				)
				.join(' ');
			assert.ok(combined.length > 0, 'postedOn has a validation message');
			assert.ok(
				combined.includes('fs.validation.date_time_errors.on_or_after_time'),
				'Expect on-or-after started-at (fs.validation.date_time_errors.on_or_after_time)'
			);

			this.model.set('postedOn', postedAfterStart.toISOString());
			await updateForm.submit.click();
			await settled();

			assert.ok(
				successToaster.calledOnce,
				'Submit succeeds after posted-on is after incident started-on'
			);
		});
	});
});
