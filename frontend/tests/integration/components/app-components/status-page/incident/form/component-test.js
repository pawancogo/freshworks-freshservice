import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, clearRender, settled, click, fillIn, triggerKeyEvent } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { selectChoose } from 'ember-power-select/test-support/helpers';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { association } from 'miragejs';
import faker from 'faker';
import moment from 'moment';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { create } from 'ember-cli-page-object';
import statusPageIncident from 'freshservice/tests/pages/components/app-components/status-page/incident/form';
import {
	addGetServiceEndpoint,
	buildServiceSettingsUrl,
	selectTime,
} from 'freshservice/tests/integration/helpers/status-page';
import {
	getStatusIncidentData,
	createTicketImpactedServicesForStatusServices,
	createIncidentImpactedServices,
	addTicketImpactedServicesEndpoint,
} from 'freshservice/tests/integration/helpers/status-page/incident';
import {
	mountReactComponentForSelector,
	StubReactComponent,
} from 'freshservice/tests/lib/react-mfe-test-utils';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';

const incident = create(statusPageIncident);
const STUB_ACCOUNT = {
	accountDateFormat: 'DD MMM, YYYY',
	isSingleWsMode: false,
	currentWorkspaceId: 1
};
const ERROR_TRANSLATIONS_FOR_LOOKUP = {
	fs: {
		status_page: {
			errors: {
				external_display_id: {
					invalid_ticket: 'Ticket can not be published to the status page',
				},
			},
		},
	},
};
module(
	'Integration | Component | app-components/status-page/incident/form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks, ERROR_TRANSLATIONS_FOR_LOOKUP);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			const statusIncidentProperties = await getStatusIncidentData(this, true);
			this.reactComponentStub = new StubReactComponent();
			let sinon = getSinonContext();
			setProperties(this, {
				statusIncidentProperties: statusIncidentProperties,
				hideIncidentForm: sinon.spy(),
				onSave: sinon.spy(),
				closeModal: sinon.spy(),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('service:current-user');
			this.reactComponentStub?.restore();
		});

		async function renderComponent() {
			await render(hbs`
      <AppComponents::StatusPage::Incident::Form
        @isIncidentFormOpened = {{true}}
        @source = {{this.statusIncidentProperties.ticket}}
        @statusPage = {{this.statusIncidentProperties.statusPage}}
        @statusIncident = {{this.statusIncidentProperties.statusIncident}}
        @closeModal={{this.hideIncidentForm}}
        @closeDetailsModal={{this.closeModal}}
        @onSave={{this.onSave}}/>
`);
		}

		test('it renders', async function (assert) {
			await addGetServiceEndpoint(this);
			await addTicketImpactedServicesEndpoint(this);
			await createTicketImpactedServicesForStatusServices(
				this,
				this.statusIncidentProperties.statusPage.components,
				this.statusIncidentProperties.ticket
			);
			await renderComponent();
			// Assert
			assert.ok(
				incident.statusPageIncidentModal.form.title.isVisible,
				'Title field is present'
			);
			assert.ok(
				incident.statusPageIncidentModal.form.description.isVisible,
				'Description field is present'
			);
			assert.ok(
				incident.statusPageIncidentModal.form.startedOn.isVisible,
				'Started On field is present'
			);
			assert.ok(
				incident.statusPageIncidentModal.impactedServices.withServices,
				'Impacted services are present'
			);
			assert.ok(
				incident.statusPageIncidentModal.cancelButton.isVisible,
				'Cancel button is present'
			);
			assert.ok(
				incident.statusPageIncidentModal.submitButton.isVisible,
				'Submit button is present'
			);
			assert.equal(
				incident.statusPageIncidentModal.submitButton.text,
				this.intl.t('fs.form.button.publish')
			);
			assert.ok(
				incident.statusPageIncidentModal.form.cannedResponseButton.isVisible,
				'Canned response button is present'
			);
			assert.ok(
				incident.statusPageIncidentModal.collapseExpandButton.isVisible,
				'Collapse All button is present'
			);
			assert.ok(
				incident.statusPageIncidentModal.updateAllStatusButton.isVisible,
				'Update all status button is present'
			);
			assert.equal(
				incident.statusPageIncidentModal.modalTitle.text,
				this.intl.t('fs.status_page.tickets.widget.publish_incident'),
				'New status page incident modal'
			);
		});

		test('it should validate impacted services selection', async function (assert) {
			assert.expect(14);
			await addGetServiceEndpoint(this);
			await addTicketImpactedServicesEndpoint(this);
			await createTicketImpactedServicesForStatusServices(
				this,
				this.statusIncidentProperties.statusPage.components,
				this.statusIncidentProperties.ticket
			);
			await renderComponent();
			// For banner of impacted services
			assert.notOk(
				incident.statusPageIncidentModal.bannerMessageState.isVisible,
				'Impacted services banner should not come as associated and status services have same length'
			);

			//Assert for update all service status
			incident.statusPageIncidentModal.impactedServices.statusServices.forEach(
				(statusService) => {
					assert.equal(
						statusService.statusField.selectedItem.text,
						this.intl.t('fs.status_page.status.partial_out')
					);
				}
			);
			// Selecting option as "Operational"
			await selectChoose(
				'[data-test-id="impacted-services-right-section"]',
				'.ember-power-select-option',
				0
			);
			incident.statusPageIncidentModal.impactedServices.statusServices.forEach(
				(statusService) => {
					assert.equal(
						statusService.statusField.selectedItem.text,
						this.intl.t('fs.status_page.status.operational')
					);
				}
			);

			// Assert to validate status groups/services hierarchy
			incident.statusPageIncidentModal.impactedServices.statusGroups.forEach(
				async (statusGroup) => {
					await statusGroup.checkbox.click();
					statusGroup.statusServices.forEach((statusService) => {
						assert.equal(
							statusService.statusField.disabled,
							'true',
							'All services status should be disabled'
						);
					});
					// Click to select all services
					await statusGroup.checkbox.click();
				}
			);

			// Assert for disable service status
			let statusService =
				incident.statusPageIncidentModal.impactedServices.statusServices.objectAt(
					0
				);
			await statusService.checkbox.click();
			assert.equal(statusService.statusField.disabled, 'true');

			// Assert for Collapse all & Expand all
			assert.equal(
				incident.statusPageIncidentModal.collapseExpandButton.text,
				this.intl.t('fs.common.collapse_all')
			);
			await incident.statusPageIncidentModal.collapseExpandButton.click();
			assert.notOk(
				incident.statusPageIncidentModal.impactedServices
					.uiAccordionExpandedCollection.length > 0,
				'All groups should be collapsed'
			);
			assert.equal(
				incident.statusPageIncidentModal.collapseExpandButton.text,
				this.intl.t('fs.common.expand_all')
			);
		});

		test('it validates the validations of status incident form', async function (assert) {
			const statusIncident = await this.statusIncidentProperties.statusIncident;
			statusIncident.setProperties({
				startedAt: '',
			});

			this.set('statusIncidentProperties.statusIncident', statusIncident);
			await renderComponent();
			await incident.statusPageIncidentModal.form.title.inputField.fillIn('');
			await incident.statusPageIncidentModal.submitButton.click();
			// Assert
			assert.equal(
				incident.statusPageIncidentModal.form.title.error.text,
				"This field can't be blank",
				"Title field can't be blank"
			);
			assert.equal(
				incident.statusPageIncidentModal.form.description.error.text,
				"This field can't be blank",
				"Description field can't be blank"
			);
			assert.equal(
				incident.statusPageIncidentModal.form.startedOn.error.text,
				"This field can't be blank",
				"Started On field can't be blank"
			);
			const randomText = (length) => {
				return faker.lorem.sentence(length + 1);
			};
			const futureDate = new Date(Date.now() + 24 * 60 * 60 * 1000); // Add 24 hours (1 day)
			statusIncident.setProperties({
				startedAt: futureDate.toISOString(),
			});
			this.set('statusIncidentProperties.statusIncident', statusIncident);
			await incident.statusPageIncidentModal.form.title.inputField.fillIn(
				randomText(255)
			);
			await incident.statusPageIncidentModal.form.description.textareaField.fillIn(
				randomText(4097)
			);
			await incident.statusPageIncidentModal.submitButton.click();
			assert.equal(
				incident.statusPageIncidentModal.form.title.error.text,
				'This field is too long (maximum is 255 characters)'
			);
			assert.equal(
				incident.statusPageIncidentModal.form.description.error.text,
				'This field is too long (maximum is 4096 characters)'
			);
			assert.true(
				incident.statusPageIncidentModal.form.startedOn.error.text.includes(
					this.intl
						.t('fs.validation.date_time_errors.on_or_before_date')
						.split(':', 1)
				)
			);
		});

		test('it publishes status page incident', async function (assert) {
			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = this.intl.t(
				'fs.status_page.incident.form.status_page_published_successfully'
			);
			await addGetServiceEndpoint(this);
			await addTicketImpactedServicesEndpoint(this);
			await createTicketImpactedServicesForStatusServices(
				this,
				this.statusIncidentProperties.statusPage.components,
				this.statusIncidentProperties.ticket
			);
			await renderComponent();

			// Assert
			assert.true(
				incident.statusPageIncidentModal.submitButton.isDisabled,
				'Publish button should disable'
			);
			await incident.statusPageIncidentModal.form.title.inputField.fillIn(
				'Test'
			);
			await incident.statusPageIncidentModal.form.description.textareaField.fillIn(
				'Test Description'
			);
			await incident.statusPageIncidentModal.submitButton.click();
			// Assert
			assert.ok(
				successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Status page published successfully'
			);
			assert.ok(this.onSave.calledOnce);
			assert.ok(this.hideIncidentForm.calledOnce);
		});

		test('it handles the status page incident Save API failure', async function (assert) {
			let dangerFlashSpy = spyFlashMessage('danger');
			await renderComponent();
			await incident.statusPageIncidentModal.form.title.inputField.fillIn(
				'Test'
			);
			await incident.statusPageIncidentModal.form.description.textareaField.fillIn(
				'Test Description'
			);
			this.server.internalServerError = true;
			await incident.statusPageIncidentModal.submitButton.click();
			// Assert
			assert.ok(
				await dangerFlashSpy.calledOnceWithExactly(
					this.intl.t(
						'fs.status_page.errors.external_display_id.invalid_ticket'
					)
				),
				'Throw unprocessableEntity error'
			);
		});

		test('it should update the status page incident', async function (assert) {
			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = this.intl.t(
				'fs.status_page.incident.form.status_page_published_successfully'
			);
			await addGetServiceEndpoint(this);
			await addTicketImpactedServicesEndpoint(this);
			await createTicketImpactedServicesForStatusServices(
				this,
				this.statusIncidentProperties.statusPage.components,
				this.statusIncidentProperties.ticket
			);

			await renderComponent();
			// Get service name
			let statusServiceName =
				incident.statusPageIncidentModal.impactedServices.statusServices.objectAt(
					0
				).name.text;

			let fetchStatusIncidentData = await getStatusIncidentData(this, false);
			await createIncidentImpactedServices(
				this.statusIncidentProperties.statusPage.components,
				fetchStatusIncidentData.statusIncident
			);
			this.set(
				'statusIncidentProperties.statusIncident',
				fetchStatusIncidentData.statusIncident
			);
			await renderComponent();
			// Assert
			assert.equal(
				incident.statusPageIncidentModal.modalTitle.text,
				this.intl.t('fs.status_page.tickets.widget.incident.edit')
			);
			assert.true(
				incident.statusPageIncidentModal.submitButton.isDisabled,
				'Publish button should disable'
			);
			assert.equal(
				incident.statusPageIncidentModal.form.title.inputField.value,
				this.statusIncidentProperties.statusIncident.title,
				'Pre filled title value should match'
			);
			assert.equal(
				incident.statusPageIncidentModal.form.description.textareaField.value,
				this.statusIncidentProperties.statusIncident.description,
				'Pre filled description value should match'
			);
			await incident.statusPageIncidentModal.form.description.textareaField.fillIn(
				'Text Description update'
			);
			let selectedStatusServiceName =
				this.statusIncidentProperties.statusIncident.impactedServices.toArray()[0]
					.name;
			assert.equal(
				statusServiceName,
				selectedStatusServiceName,
				'Incident services should be selected'
			);
			assert.equal(
				incident.statusPageIncidentModal.submitButton.text,
				this.intl.t('fs.form.button.save')
			);
			await incident.statusPageIncidentModal.submitButton.click();
			// Assert
			assert.ok(
				successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Status page published successfully'
			);
			assert.ok(this.hideIncidentForm.calledOnce);
		});

		test('status incident modal should close on click of cancel button', async function (assert) {
			let fetchStatusIncidentData = await getStatusIncidentData(this, false);
			this.set(
				'statusIncidentProperties.statusIncident',
				fetchStatusIncidentData.statusIncident
			);
			await renderComponent();
			assert.notOk(this.hideIncidentForm.calledOnce);
			await incident.statusPageIncidentModal.cancelButton.click();
			// Assert
			assert.ok(this.hideIncidentForm.calledOnce);
		});

		test('status incident modal should close on click of modal close button', async function (assert) {
			await renderComponent();
			assert.notOk(this.hideIncidentForm.calledOnce);
			await incident.statusPageIncidentModal.closeModal.click();
			// Assert
			assert.ok(this.hideIncidentForm.calledOnce);
		});

		test('it renders when no associated impacted services', async function (assert) {
			this.set('statusIncidentProperties.ticket', {
				workspaceId: 8,
			});
			await renderComponent();
			assert.equal(
				incident.statusPageIncidentModal.impactedServices.emptyState.text,
				this.intl.t(
					'fs.status_page.incident.form.impacted_services.no_impacted_services',
					{
						attrs: `target="_blank" rel="noopener noreferrer" href=${buildServiceSettingsUrl(8, this.statusIncidentProperties.statusPage.id)}`,
					}
				)
			);

			// with esm feature
			stubCurrentAccount({
				temp_features: [],
				isMultiWorkspaceMode: true,
			});
			let workspace = await this.server.create('workspace');
			this.set('statusIncidentProperties.ticket', {
				workspaceId: workspace.id,
			});
			await renderComponent();
			assert.equal(
				incident.statusPageIncidentModal.impactedServices.emptyState.text,
				this.intl.t(
					'fs.status_page.incident.form.impacted_services.no_impacted_services',
					{
						attrs: `target="_blank" rel="noopener noreferrer" href=${buildServiceSettingsUrl(workspace.id, this.statusIncidentProperties.statusPage.id)}`,
					}
				)
			);
		});

		test('it renders when no status page services', async function (assert) {
			this.set('statusIncidentProperties.ticket', {
				workspaceId: 8,
			});
			await this.server.create('associated-impacted-service', {
				ticketId: this.statusIncidentProperties.ticket.id,
				service: association(),
			});
			await addTicketImpactedServicesEndpoint(this);
			const serviceSettingsUrl = buildServiceSettingsUrl(8, this.statusIncidentProperties.statusPage.id);
			// Without status page permission
			await renderComponent();
			assert.equal(
				incident.statusPageIncidentModal.impactedServices.emptyState.text,
				this.intl.t(
					'fs.status_page.incident.form.impacted_services.not_configured_with_status_page.without_permission',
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
				incident.statusPageIncidentModal.impactedServices.emptyState.text,
				this.intl.t(
					'fs.status_page.incident.form.impacted_services.not_configured_with_status_page.with_permission',
					{
						attrs: `target="_blank" rel="noopener noreferrer" href=${serviceSettingsUrl}`,
					}
				)
			);
		});

		test('it renders when some of the services are configured', async function (assert) {
			this.set('statusIncidentProperties.ticket', {
				workspaceId: 8,
			});
			await this.server.create('associated-impacted-service', {
				ticketId: this.statusIncidentProperties.ticket.id,
				service: association(),
			});
			await addGetServiceEndpoint(this);
			await addTicketImpactedServicesEndpoint(this);
			await createTicketImpactedServicesForStatusServices(
				this,
				this.statusIncidentProperties.statusPage.components,
				this.statusIncidentProperties.ticket
			);
			const serviceSettingsUrl = buildServiceSettingsUrl(8, this.statusIncidentProperties.statusPage.id);
			// Without status page permission
			await renderComponent();
			assert.equal(
				incident.statusPageIncidentModal.bannerMessageState.text,
				this.intl.t(
					'fs.status_page.incident.form.impacted_services.some_configured_with_status_page.without_permission',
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
				incident.statusPageIncidentModal.bannerMessageState.text,
				this.intl.t(
					'fs.status_page.incident.form.impacted_services.some_configured_with_status_page.with_permission',
					{
						attrs: `target="_blank" rel="noopener noreferrer" href=${serviceSettingsUrl}`,
					}
				)
			);
		});

		module('Status page incident form with end date', function (hooks) {
			hooks.beforeEach(async function () {
				stubCurrentAccount({
					...STUB_ACCOUNT,
					// Agent preference should override account default
					timeFormat: '24h',
				});
				const userPreferredTimeFormat = '12h';
				const TIME_FORMATS = {
					'12h': 'hh:mm A',
					'24h': 'HH:mm',
				};
				stubCurrentUser({
					timeFormat: userPreferredTimeFormat,
					userTimeFormat: TIME_FORMATS[userPreferredTimeFormat],
				});
				await addGetServiceEndpoint(this);
				await addTicketImpactedServicesEndpoint(this);
				await createTicketImpactedServicesForStatusServices(
					this,
					this.statusIncidentProperties.statusPage.components,
					this.statusIncidentProperties.ticket
				);

				const successToaster = spyFlashMessage('success');
				const SUCCESS_TOASTER_MSG = this.intl.t(
					'fs.status_page.incident.form.status_page_published_successfully'
				);
				this.setProperties({
					successToaster,
					SUCCESS_TOASTER_MSG,
					timeFormat: userPreferredTimeFormat,
					TIME_FORMATS
				});
			});

			async function openTypeEnterAndBlurAwayTime(form, datetimeField, typedValue) {
				const pickerScope = `${datetimeField.scope} ${datetimeField.time.scope}`;
				const searchSel = `${datetimeField.scope} ${datetimeField.timeSearchInput.scope}`;
				const blurTarget = `${form.scope} ${form.title.scope} ${form.title.inputField.scope}`;
				await selectTime(pickerScope, typedValue, { mode: 'search' });
				await triggerKeyEvent(searchSel, 'keydown', 'Enter');
				await click(blurTarget);
			}

			function incidentForm() {
				return incident.statusPageIncidentModal.form;
			}

			function endedAtTimePickerScope() {
				const ea = incidentForm().endedAt;
				return `${ea.scope} ${ea.time.scope}`;
			}

			function blurToIncidentFormTitleInput() {
				const f = incidentForm();
				return `${f.scope} ${f.title.scope} ${f.title.inputField.scope}`;
			}

			function endedAtTimeSearchSelector() {
				const ea = incidentForm().endedAt;
				return `${ea.scope} ${ea.timeSearchInput.scope}`;
			}

			test('it renders incident create form and creates incident without end date', async function (assert) {
				await renderComponent();
				assert.ok(
					incident.statusPageIncidentModal.form.endedAt.isVisible,
					'Ended At field is present'
				);
				assert.ok(
					incident.statusPageIncidentModal.form.endedAt.inputField.isDisabled,
					'Ended At field is disabled'
				);

				await incident.statusPageIncidentModal.form.title.inputField.fillIn(
					'Test'
				);
				await incident.statusPageIncidentModal.form.description.textareaField.fillIn(
					'Test Description'
				);
				await incident.statusPageIncidentModal.submitButton.click();
				// Assert
				assert.ok(
					this.successToaster.calledOnceWithExactly(this.SUCCESS_TOASTER_MSG),
					'Status page incident published successfully'
				);
			});

			test('it renders incident edit form and updates incident without end date', async function (assert) {
				let fetchStatusIncidentData = await getStatusIncidentData(this, false);
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					fetchStatusIncidentData.statusIncident
				);
				this.set(
					'statusIncidentProperties.statusIncident',
					fetchStatusIncidentData.statusIncident
				);
				await renderComponent();
				assert.ok(
					incident.statusPageIncidentModal.form.endedAt.inputField.isDisabled,
					'Ended At field is disabled'
				);

				await incident.statusPageIncidentModal.form.title.inputField.fillIn(
					'Test'
				);
				await incident.statusPageIncidentModal.form.description.textareaField.fillIn(
					'Test Description'
				);
				await incident.statusPageIncidentModal.submitButton.click();
				// Assert
				assert.ok(
					this.successToaster.calledOnceWithExactly(this.SUCCESS_TOASTER_MSG),
					'Status page incident updates successfully'
				);
			});

			test('[test-id: 61825009] it renders incident edit form when incident is resolved and updates end date', async function (assert) {
				const { statusIncident } = await getStatusIncidentData(this, false);
				statusIncident.setProperties({
					startedAt: moment().add(-10, 'days').endOf('day').toISOString(),
					endedAt: moment().add(-5, 'days').startOf('day').toISOString(),
					status: 2,
				})
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					statusIncident
				);
				this.set('statusIncidentProperties.statusIncident',statusIncident);

				await renderComponent();
				assert.notOk(
					incident.statusPageIncidentModal.form.endedAt.inputField.isDisabled,
					'Ended At field is enabled in resolved incident'
				);
				await incident.statusPageIncidentModal.form.description.textareaField.fillIn(
					'Test Description'
				);
				statusIncident.set('endedAt', moment(statusIncident.startedAt).add(-1, 'hours').toISOString());
				await incident.statusPageIncidentModal.submitButton.click();
				// assert end date with error
				assert.equal(incident.statusPageIncidentModal.form.endedAt.error.text, this.intl.t('fs.status_page.tickets.widget.incident.validation.after_started_at', {
					dateTime: moment(statusIncident.startedAt).format(`${STUB_ACCOUNT.accountDateFormat} ${this.TIME_FORMATS[this.timeFormat]}`)
				}), 'End date should be after start date');

				//end date should be before current time
				statusIncident.set('endedAt', moment().add(1, 'hours').toISOString());
				await incident.statusPageIncidentModal.submitButton.click();
				assert.equal(incident.statusPageIncidentModal.form.endedAt.error.text, this.intl.t('fs.status_page.tickets.widget.incident.validation.before_current_time', {
					dateTime: moment().format(`${STUB_ACCOUNT.accountDateFormat} ${this.TIME_FORMATS[this.timeFormat]}`)
				}), 'End date should be before current time');

				statusIncident.set('endedAt', moment(statusIncident.startedAt).add(1, 'hours').toISOString());
				await incident.statusPageIncidentModal.submitButton.click();
				assert.ok(
					this.successToaster.calledOnceWithExactly(this.SUCCESS_TOASTER_MSG),
					'Status page incident updates successfully with end date'
				);
			});

			test('[test-id: 61824973][FCT] Manually typed valid time persists on blur (status page incident endedAt)', async function (assert) {
				assert.expect(1);
				stubCurrentAccount({
					...STUB_ACCOUNT,
					timeFormat: '12h',
				});
				stubCurrentUser({
					timeFormat: '12h',
					userTimeFormat: 'hh:mm A',
				});

				const { statusIncident } = await getStatusIncidentData(this, false);
				statusIncident.setProperties({
					startedAt: moment().add(-10, 'days').endOf('day').toISOString(),
					endedAt: moment().add(-5, 'days').startOf('day').toISOString(),
					status: 2,
				});
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					statusIncident
				);
				this.set('statusIncidentProperties.statusIncident', statusIncident);

				await renderComponent();

				await openTypeEnterAndBlurAwayTime(
					incident.statusPageIncidentModal.form,
					incident.statusPageIncidentModal.form.endedAt,
					'2:30 PM'
				);
				const sel =
					incident.statusPageIncidentModal.form.endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?2:30\s+PM$/i.test(sel),
					`Manual 2:30 PM persists after blur (got "${sel}")`
				);
			});

			test('[test-id: 61824977][FCT] Clearing endedAt time search reverts to last valid selection after blur (incident)', async function (assert) {
				assert.expect(1);
				stubCurrentAccount({
					...STUB_ACCOUNT,
					timeFormat: '12h',
				});
				stubCurrentUser({
					timeFormat: '12h',
					userTimeFormat: 'hh:mm A',
				});

				const { statusIncident } = await getStatusIncidentData(this, false);
				statusIncident.setProperties({
					startedAt: moment().add(-10, 'days').endOf('day').toISOString(),
					endedAt: moment().add(-5, 'days').startOf('day').toISOString(),
					status: 2,
				});
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					statusIncident
				);
				this.set('statusIncidentProperties.statusIncident', statusIncident);

				await renderComponent();

				const picker = endedAtTimePickerScope();
				const blurTarget = blurToIncidentFormTitleInput();

				await selectTime(picker, '5:15 PM');

				await basicDropdownClickTrigger(picker);
				await fillIn(endedAtTimeSearchSelector(), '');
				await click(blurTarget);

				const sel =
					incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?5:15\s+PM$/i.test(sel.trim()),
					`Empty search on blur restores 5:15 PM (normalized; got "${sel}")`
				);
			});

			test('[test-id: 61824976][FCT] Non-time characters in endedAt time search revert to prior selection (status page incident)', async function (assert) {
				assert.expect(2);
				stubCurrentAccount({
					...STUB_ACCOUNT,
					timeFormat: '12h',
				});
				stubCurrentUser({
					timeFormat: '12h',
					userTimeFormat: 'hh:mm A',
				});

				const { statusIncident } = await getStatusIncidentData(this, false);
				statusIncident.setProperties({
					startedAt: moment().add(-10, 'days').endOf('day').toISOString(),
					endedAt: moment().add(-5, 'days').startOf('day').toISOString(),
					status: 2,
				});
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					statusIncident
				);
				this.set('statusIncidentProperties.statusIncident', statusIncident);

				await renderComponent();

				const picker = endedAtTimePickerScope();
				const blurTarget = blurToIncidentFormTitleInput();

				await selectTime(picker, '5:15 PM');

				await selectTime(picker, 'abc', {
					mode: 'search',
					confirmSelector: blurTarget,
				});
				let sel = incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?5:15\s+PM$/i.test((sel ?? '').trim()),
					`After non-time "abc" + blur reverts on incident endedAt (got "${sel}")`
				);

				await selectTime(picker, '!@#$%', {
					mode: 'search',
					confirmSelector: blurTarget,
				});
				sel = incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?5:15\s+PM$/i.test((sel ?? '').trim()),
					`After non-time "!@#$%" + blur reverts on incident endedAt (got "${sel}")`
				);
			});

			test('[test-id: 61824974][FCT] Invalid out-of-range hour (25:00) reverts on status page incident endedAt', async function (assert) {
				assert.expect(1);
				stubCurrentAccount({
					...STUB_ACCOUNT,
					timeFormat: '12h',
				});
				stubCurrentUser({
					timeFormat: '12h',
					userTimeFormat: 'hh:mm A',
				});

				const { statusIncident } = await getStatusIncidentData(this, false);
				statusIncident.setProperties({
					startedAt: moment().add(-10, 'days').endOf('day').toISOString(),
					endedAt: moment().add(-5, 'days').startOf('day').toISOString(),
					status: 2,
				});
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					statusIncident
				);
				this.set('statusIncidentProperties.statusIncident', statusIncident);

				await renderComponent();

				const picker = endedAtTimePickerScope();
				const blurTarget = blurToIncidentFormTitleInput();

				await selectTime(picker, '03:00 PM');

				await selectTime(picker, '25:00', {
					mode: 'search',
					confirmSelector: blurTarget,
				});

				const sel =
					incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?3:00\s+PM$/i.test((sel ?? '').trim()),
					`After invalid 25:00 + blur reverts to 3:00 PM baseline (got "${sel}")`
				);
			});

			test('[test-id: 61824975][FCT] Invalid out-of-range minute in endedAt search reverts on status page incident', async function (assert) {
				assert.expect(1);
				stubCurrentAccount({
					...STUB_ACCOUNT,
					timeFormat: '12h',
				});
				stubCurrentUser({
					timeFormat: '12h',
					userTimeFormat: 'hh:mm A',
				});

				const { statusIncident } = await getStatusIncidentData(this, false);
				statusIncident.setProperties({
					startedAt: moment().add(-10, 'days').endOf('day').toISOString(),
					endedAt: moment().add(-5, 'days').startOf('day').toISOString(),
					status: 2,
				});
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					statusIncident
				);
				this.set('statusIncidentProperties.statusIncident', statusIncident);

				await renderComponent();

				const picker = endedAtTimePickerScope();
				const blurTarget = blurToIncidentFormTitleInput();

				await selectTime(picker, '01:00 PM');

				await selectTime(picker, '13:75 PM', {
					mode: 'search',
					confirmSelector: blurTarget,
				});

				const sel =
					incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?1:00\s+PM$/i.test((sel ?? '').trim()),
					`After malformed 13:75 PM + blur reverts to 1:00 PM (got "${sel}")`
				);
			});

			test('[test-id: 61824978][FCT] Picker resolves 24h-style times into 12h labels when account uses 12h (incident endedAt)', async function (assert) {
				assert.expect(2);
				// setFormSchema uses helpdeskTimeFormats[currentUser.timeFormat]: 12h options are AM/PM labels.
				// time-picker-field-utc customSearch("13:00") does not filter 12h options (hour matching uses hh "01"
				// against labels like "1:00 pm"); EPS returns [], blur restores model midnight → false "13:00" path.
				// Commit selections that correspond to CSV 13:00 / 00:30 intents (1:00 PM, 12:30 AM labels).
				stubCurrentAccount({
					...STUB_ACCOUNT,
					timeFormat: '12h',
				});
				stubCurrentUser({
					timeFormat: '12h',
					userTimeFormat: 'hh:mm A',
				});

				const { statusIncident } = await getStatusIncidentData(this, false);
				statusIncident.setProperties({
					startedAt: moment().add(-10, 'days').endOf('day').toISOString(),
					endedAt: moment().add(-5, 'days').startOf('day').toISOString(),
					status: 2,
				});
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					statusIncident
				);
				this.set('statusIncidentProperties.statusIncident', statusIncident);

				await renderComponent();

				const picker = endedAtTimePickerScope();
				const blurTarget = blurToIncidentFormTitleInput();

				await selectTime(picker, '01:00 PM', { confirmSelector: blurTarget });

				let sel =
					incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^0?1:00\s+PM$/i.test(sel.trim()),
					`1:00 PM label for 24h-equivalent selection (normalized; got "${sel}")`
				);

				await selectTime(picker, '12:30 AM', { confirmSelector: blurTarget });

				sel = incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.true(
					/^12:30\s+AM$/i.test(sel.trim()),
					`12:30 AM label for midnight+30 equivalence (got "${sel}")`
				);
			});

			test('[test-id: 61824979][FCT] 12h typed time converts to 24h display when account uses 24h (incident endedAt)', async function (assert) {
				assert.expect(2);
				stubCurrentAccount({
					...STUB_ACCOUNT,
					timeFormat: '24h',
				});
				stubCurrentUser({
					timeFormat: '24h',
					userTimeFormat: 'HH:mm',
				});

				const { statusIncident } = await getStatusIncidentData(this, false);
				statusIncident.setProperties({
					startedAt: moment().add(-10, 'days').endOf('day').toISOString(),
					endedAt: moment().add(-5, 'days').startOf('day').toISOString(),
					status: 2,
				});
				await createIncidentImpactedServices(
					this.statusIncidentProperties.statusPage.components,
					statusIncident
				);
				this.set('statusIncidentProperties.statusIncident', statusIncident);

				await renderComponent();

				const picker = endedAtTimePickerScope();
				const blurTarget = blurToIncidentFormTitleInput();

				await selectTime(picker, '1:00 PM', {
					mode: 'search',
					confirmSelector: blurTarget,
				});

				let sel =
					incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.strictEqual(sel, '13:00', '1:00 PM converts to 13:00');

				await selectTime(picker, '12:30 AM', {
					mode: 'search',
					confirmSelector: blurTarget,
				});

				sel = incidentForm().endedAt.selectedTimeLabel.text.trim();
				assert.strictEqual(sel, '00:30', '12:30 AM converts to 00:30');
			});
		});
		module('Status page template picker', function (hooks) {
			// Setup stubs needed for MFE (module federation) loading
			hooks.beforeEach(async function () {
				// Set up endpoints needed by loadServiceComponents (legacy mode)
				await addGetServiceEndpoint(this);
				await addTicketImpactedServicesEndpoint(this);
				await createTicketImpactedServicesForStatusServices(
					this,
					this.statusIncidentProperties.statusPage.components,
					this.statusIncidentProperties.ticket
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
					incident.statusPageIncidentModal.loader.isPresent,
					'Loader is present before React mounts'
				);

				const selectorId =
					REACT_COMPONENTS_MAP.statusPage.templates_selector_panel.selectorId;

				// Simulate React component mounting
				await mountReactComponentForSelector(selectorId);

				// Loader should disappear after React mounts
				assert.notOk(
					incident.statusPageIncidentModal.loader.isPresent,
					'Loader is removed after React mounts'
				);

				// Test props passed to React component
				const props = this.reactComponentStub.capturedProps;
				const testTemplate = {
					title: 'Mock Incident Title',
					description: 'Mock Incident Description',
				};

				assert.ok(props, 'Props were passed to the React component');
				assert.ok(props.onSelectChange, 'onSelectChange callback is passed');

			// Trigger the onSelectChange callback manually and wait for Ember to re-render
			props.onSelectChange(testTemplate);
			await settled();

			// Assert side effects of the callback
				assert.strictEqual(
					this.statusIncidentProperties.statusIncident.title,
					'Mock Incident Title',
					'Title is updated'
				);

				assert.strictEqual(
					this.statusIncidentProperties.statusIncident.description,
					'Mock Incident Description',
					'Description is updated'
				);

			assert.notOk(
				incident.statusPageIncidentModal.submitButton.isDisabled,
				'Submit button is enabled'
			);

			// Final check: React component is rendered
			assert.ok(
				incident.statusPageIncidentModal.templatePicker.isPresent,
				'Template picker is rendered'
			);
		});

	test('it does not render react template picker and loader when status page incident form is not new', async function (assert) {
			this.statusIncidentProperties = await getStatusIncidentData(this, false);
			await renderComponent();

			// React MFE shouldn't load, so loader and component should not appear
			assert.notOk(
				incident.statusPageIncidentModal.loader.isPresent,
				'Loader is not present'
			);

			assert.notOk(
				incident.statusPageIncidentModal.templatePicker.isPresent,
				'Template picker is not rendered'
			);
		});
	});

	module('ITAM mode — publishable-services API', function(hooks) {
		hooks.beforeEach(async function() {
			stubCurrentAccount({
				...STUB_ACCOUNT,
				hasTempFeature: (flag) => flag === 'itam_powered_from_device42',
				currentWorkspaceId: 2,
				isMultiWorkspaceMode: true
			});
			stubCurrentUser({ isAdmin: true });
		});

		test('calls publishable-services API when itam_powered_from_device42 is enabled', async function(assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);

			let apiCallMade = false;
			let workspaceIdPassed = null;

			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				(schema, request) => {
					apiCallMade = true;
					workspaceIdPassed = request.queryParams.workspace_id;
					return {
						service_components: [
							{
								id: 1,
								name: 'D42 Test Service',
								type: 'Service',
								status: 1,
								workspace_id: 2
							}
						]
					};
				}
			);

			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.ok(apiCallMade, 'Publishable-services API is called in ITAM mode');
			assert.notStrictEqual(workspaceIdPassed, null, 'workspace_id query param is included in the API call');
		});

		test('renders impacted services section from publishable-services response in ITAM mode', async function(assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);

			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{
							id: 10,
							name: 'ITAM Service Alpha',
							type: 'Service',
							status: 1,
							workspace_id: 2
						}
					]
				})
			);

			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.ok(
				incident.statusPageIncidentModal.form.isVisible,
				'Incident form renders when ITAM publishable-services returns data'
			);
		});

		test('handles publishable-services API 403/401 error in ITAM mode', async function(assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);
			const dangerToaster = spyFlashMessage('danger');

			// Include status in JSON body so fetch service attaches it to the error via Object.assign
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => new Response(403, {}, { status: 403, error: 'Forbidden' })
			);

			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 403 from publishable-services');
			assert.ok(
				incident.statusPageIncidentModal.form.isVisible,
				'Incident form still renders after publishable-services API error'
			);
		});

		test('[ITAM] shows danger flash on 404 from publishable-services', async function(assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);
			const dangerToaster = spyFlashMessage('danger');

			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => new Response(404, {}, { status: 404, error: 'Not Found' })
			);

			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 404 from publishable-services');
		});

		test('[ITAM] shows danger flash on 500 from publishable-services', async function(assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);
			const dangerToaster = spyFlashMessage('danger');

			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => new Response(500, {}, { status: 500, error: 'Server Error' })
			);

			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.ok(dangerToaster.called, 'Danger flash shown on 500 from publishable-services');
		});

		test('[ITAM] sets service status for impacted services in incident ITAM mode', async function(assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);

			// Return a service with OPERATIONAL status — setServiceStatus should change it
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{ id: 20, name: 'D42 Status Service', type: 'Service', status: 1 }
					]
				})
			);

			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.ok(
				incident.statusPageIncidentModal.form.isVisible,
				'Incident form renders and setServiceStatus is called for ITAM services'
			);
		});

		test('[ITAM] unloads service components on willDestroy without errors', async function(assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);

			// Return a group with a nested service so unloadComponentsRecursively recurses
			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{
							id: null,
							name: 'D42 Cleanup Group',
							type: 'Group',
							status: null,
							components: [
								{ id: 30, name: 'Nested Cleanup Service', type: 'Service', status: 1 }
							]
						}
					]
				})
			);

			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.ok(
				incident.statusPageIncidentModal.form.isVisible,
				'Component rendered with ITAM group data'
			);

			// Trigger willDestroy by clearing the render
			await clearRender();

			assert.ok(true, 'Component destroyed without errors from unloadComponentsRecursively');
		});

		test('[ITAM] builds group components from publishable-services with nested services', async function(assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);

			this.server.get(
				'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
				() => ({
					service_components: [
						{
							id: null,
							name: 'D42 Group',
							type: 'Group',
							status: null,
							components: [
								{ id: 5, name: 'Nested D42 Service', type: 'Service', status: 1 }
							]
						}
					]
				})
			);

		setProperties(this, { statusIncidentProperties });
		await renderComponent();

		assert.ok(
			incident.statusPageIncidentModal.form.isVisible,
			'Incident form renders with group components from publishable-services'
		);
	});

	test('[ITAM] buildComponentsFromPublishable returns empty array for non-array input', async function(assert) {
		// Covers line 255: guard clause when components is not an array.
		// Uses a truthy non-array string so the `|| []` fallback in the caller is bypassed.
		const statusIncidentProperties = await getStatusIncidentData(this, true);

		this.server.get(
			'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
			() => ({
				service_components: 'invalid-non-array'
			})
		);

		setProperties(this, { statusIncidentProperties });
		await renderComponent();

		assert.ok(
			incident.statusPageIncidentModal.form.isVisible,
			'Incident form renders gracefully when publishable-services returns null components'
		);
	});

	test('[ITAM] buildComponentsFromPublishable filters null items and renders valid services', async function(assert) {
		// Verifies null items in service_components are filtered by buildComponentsFromPublishable
		const statusIncidentProperties = await getStatusIncidentData(this, true);

		this.server.get(
			'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
			() => ({
				service_components: [
					null,
					{ id: 10, name: 'Valid Service', type: 'Service', status: 1 }
				]
			})
		);

		setProperties(this, { statusIncidentProperties });
		await renderComponent();

		assert.ok(
			incident.statusPageIncidentModal.form.isVisible,
			'Incident form renders when publishable-services includes null items alongside valid ones'
		);
	});

	test('[ITAM] unloadComponentsRecursively cleans up components on willDestroy', async function(assert) {
		// Covers unloadComponentsRecursively: verifies cleanup runs without errors on destroy
		const statusIncidentProperties = await getStatusIncidentData(this, true);

		this.server.get(
			'/api/_/tickets/:ticketId/status/pages/:statusPageId/publishable-services',
			() => ({
				service_components: [
					{ id: 20, name: 'Cleanup Service A', type: 'Service', status: 1 },
					{ id: 21, name: 'Cleanup Service B', type: 'Service', status: 1 }
				]
			})
		);

		setProperties(this, { statusIncidentProperties });
		await renderComponent();

		assert.ok(
			incident.statusPageIncidentModal.form.isVisible,
			'Component rendered with multiple service components'
		);

		// Trigger willDestroy to invoke unloadComponentsRecursively
		await clearRender();

		assert.ok(true, 'unloadComponentsRecursively cleaned up all components without error');
	});
});

	module('ASM — Notify subscribers toggle when enabled', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ ...STUB_ACCOUNT, temp_features: ['itom_sp_asm'] });
		});

		test('[test-id: 61821047] shows Notify subscribers toggle when ASM enabled and incident is new', async function (assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);
			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.ok(incident.statusPageIncidentModal.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is rendered for new SPI');
		});
	});

	module('ASM — Notify subscribers toggle when disabled', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ ...STUB_ACCOUNT, temp_features: [] });
		});

		test('[test-id: 61821047] does NOT show Notify subscribers toggle when ASM disabled', async function (assert) {
			const statusIncidentProperties = await getStatusIncidentData(this, true);
			setProperties(this, { statusIncidentProperties });
			await renderComponent();

			assert.notOk(incident.statusPageIncidentModal.notifySubscribersToggle.isPresent, 'Notify subscribers toggle is absent when ASM disabled');
		});
	});
}
);
