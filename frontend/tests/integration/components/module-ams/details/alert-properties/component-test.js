import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, waitFor, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set } from '@ember/object';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import alertDetails from 'freshservice/tests/pages/components/module-ams/alert-details';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import TimeUtil from 'freshservice/utils/time-util';
import ALERT_FORM_FIELDS from 'freshservice/mirage/fixtures/alert-form-fields';

const TEST_ACCOUNT = {
	custom_translations: { module_names: { department: 'department' } },
	features: ['alert_management', 'service_awareness'],
};

const TEST_ERM_ACCOUNT = {
	features: ['alert_management'],
	temp_features: [],
};
const DELETED_USER_ID = 111;

async function renderComponent() {
	await render(
		hbs`<ModuleAms::Details::AlertProperties @model={{this.model}}
			@formFields={{this.formFields}}
			@isLoading={{false}}
		/>`
	);
}

module(
	'Integration | Component | module-ams | details | alert-properties',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		const TEST_USER = {
			privileges: ['view_alerts', 'manage_alerts'],
		};

		async function createAndInitializeModel(data = {}, traits = []) {
			const record = this.server.create('alert', data, ...traits);
			const model = await this.store.findRecord('alert', record.id);
			set(this, 'model', model);
			return model;
		}

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.moment = this.owner.lookup('service:moment');
			this.dateTimeFormats = this.owner.lookup('service:date-time-formats');

			this.server.create('user');

			this.server.loadFixtures('agents_groups');
			this.store.pushPayload({ ...agentGroups });
			stubCurrentAccount(TEST_ACCOUNT);
			stubCurrentUser(TEST_USER);

		});

		hooks.afterEach(function () {
			sinon.restore();
			this.owner.unregister('service:store');
			this.owner.unregister('service:store');
			this.owner.unregister('service:moment');
			this.owner.unregister('service:date-time-formats');
		});

		test('render all the data without error', async function (assert) {
			const service = this.server.create('service', {
				id: 1,
				display_id: 1,
				workspace_id: 8,
				user_id: 1,
				asset_ref_id: 11,
				asset_type_id: 11,
			}, 'withTypeFields');

			await createAndInitializeModel.call(this, { state: 'open', assets: [{ id: 1 }] });
			await renderComponent();

			assert.ok(alertDetails.isAlertPropertiesVisible, 'Alert properties side pane is present as expected');
			assert.equal(alertDetails.alertPropertiesSeverityText, this.model.severity, 'Severity is present as expected');
			assert.equal(alertDetails.alertPropertiesIntegrationNameText, this.model.integrationName, 'Integration name is present as expected');
			assert.equal(alertDetails.alertPropertiesSourceNameText, this.model.sourceName, 'Source name is present as expected');
			assert.equal(alertDetails.alertPropertiesNodeNameText, this.model.node, 'Node name is present as expected');
			assert.equal(alertDetails.alertPropertiesResourceNameText, this.model.resource, 'Resource name is present as expected');
			assert.equal(alertDetails.alertPropertiesMetricNameText, this.model.metricName, 'Metric name is present as expected');
			assert.equal(alertDetails.alertPropertiesTagsText, this.model.tags.join(' '), 'Tags is present as expected');
			assert.equal(alertDetails.alertPropertiesServiceNameText, service.name, 'Service name is present as expected');
		});

		test('alert should have acknowledgeBy if it is resolved one', async function (assert) {
			await createAndInitializeModel.call(this, { state: 'resolved' }, ['withAcknowledgedBy']);
			await renderComponent();
			assert.ok(
				alertDetails.isAlertPropertiesVisible,
				'Alert properties side pane is present as expected'
			);
		});

		test('alert should get resolved if we selected "Resolved" option', async function (assert) {
			await createAndInitializeModel.call(this, { state: 'open' },['withAcknowledgedBy']);
			await renderComponent();

			await alertDetails.clickAlertPropertiesStatusDD();
			await alertDetails.selectResolveOption();

			const format = this.dateTimeFormats.getFormat['fullDateTimeAt'];
			const acknowledgedAt = TimeUtil.formatDate(
				this.model.acknowledgedAt,
				format,
				this.moment
			);
			assert.equal(
				alertDetails.alertPropertiesAckByText,
				this.intl.t('fs.ams.acknowledged_name_date', {
					name: this.model.acknowledgedByName,
					date: acknowledgedAt,
				}),
				'Properties updated with agent name properly'
			);
		});

		test('should render User as forgotten if alert resolved by user is deleted', async function (assert) {
			this.server.create('user', {
				id: DELETED_USER_ID,
				deleted: true,
				name: 'Forgotten Agent',
			});
			const format = this.dateTimeFormats.getFormat['fullDateTimeAt'];
			const acknowledgedAt = TimeUtil.formatDate(
				new Date(),
				format,
				this.moment
			);
			await createAndInitializeModel.call(this, { state: 'open', acknowledgedAt, acknowledgedBy: DELETED_USER_ID });
			await renderComponent();

			assert.equal(
				alertDetails.alertPropertiesAckByText,
				this.intl.t('fs.ams.acknowledged_name_date', {
					name: this.model.acknowledgedByName,
					date: acknowledgedAt,
				})
			);
			assert.ok(
				alertDetails.alertPropertiesAckByText.includes('Forgotten'),
				'Forgotten user is fetched and displayed properly'
			);
		});

		test('resource should be shown as link', async function (assert) {
			stubCurrentAccount(TEST_ERM_ACCOUNT);
			await createAndInitializeModel.call(this, {}, ['withResourceAssetId']);
			await renderComponent();
			assert.ok(alertDetails.isAlertPropertiesVisible, 'Alert properties side pane is present as expected');
			assert.equal(alertDetails.alertPropertiesResourceLinkText, this.model.resource, 'Resource name is shown properly');
			assert.ok(alertDetails.isResourceLink, 'Resource shown as a link');
			assert.equal(alertDetails.resourceNameLink, `/cmdb/items/${this.model.resourceAssetId}`);
		});

		test('should render custom alert fields', async function (assert) {
			TEST_ERM_ACCOUNT.temp_features = ['itom_alert_custom_fields'];
			stubCurrentAccount(TEST_ERM_ACCOUNT);

			await createAndInitializeModel.call(this, {}, ['withCustomFields']);

			this.moduleFields = this.owner.lookup('service:module-fields');
			this.formFields = ALERT_FORM_FIELDS.alert_form_fields;

			await renderComponent();

			assert.ok(
				alertDetails.isBusinessImpactViewMoreLinkVisible,
				'Business Impact view more link is present'
			);
			assert.equal(
				alertDetails.alertPropertyCpuPercentageText,
				this.model.customFields.cpu_percentage,
				'CPU Percentage is present as expected'
			);
			assert.equal(
				alertDetails.alertPropertyThresholdText,
				this.model.customFields.threshold,
				'Threshold is present as expected'
			);
			assert.equal(
				alertDetails.alertPropertyNodeText,
				this.model.node,
				'Node is present as expected'
			);
			this.formFields = [];
		});

		test('should open side modal when clicking on view more link in alert property', async function (assert) {
			TEST_ERM_ACCOUNT.temp_features = ['itom_alert_custom_fields'];
			stubCurrentAccount(TEST_ERM_ACCOUNT);

			await createAndInitializeModel.call(this, {}, ['withCustomFields']);
			this.formFields = ALERT_FORM_FIELDS.alert_form_fields;

			await renderComponent();

			await alertDetails.clickBusinessImpactViewMoreLink();

			assert.equal(
				alertDetails.modalContentText,
				this.model.customFields.business_impact,
				'Business Impact content is displayed in modal'
			);
		});

		test('impactedServicesTitleKey and impactedServicesSubTitleKey getters are evaluated with D42 enabled', async function (assert) {
			const D42_ENABLED_ACCOUNT = {
				custom_translations: { module_names: { department: 'department' } },
				features: ['alert_management', 'service_awareness'],
				isD42Enabled: true,
			};
			stubCurrentAccount(D42_ENABLED_ACCOUNT);

			// Register a stub component for ModuleAms::Services::MappedServices to prevent modal rendering entirely
			this.owner.register('template:components/module-ams/services/mapped-services', hbs`<div class="stubbed-mapped-services" data-test-modal-title="{{@modalTitle}}" data-test-modal-subtitle="{{@subTitle}}"></div>`);

			// Mock D42 business services API endpoint
			this.server.get('/api/_/itam/internal/config-items', (schema, request) => {
				const businessappIds = request.queryParams.businessapps?.split(',') || [];
				return {
					businessapps: businessappIds.map(id => ({
						businessapp_id: parseInt(id),
						name: `Business Service ${id}`,
						app_type: 'Commercial Off the Shelf (COTS)',
						health_status: 'Healthy',
						impact: 'High'
					}))
				};
			});

		this.server.create('service', { id: 1, display_id: 1, workspace_id: 8 }, 'withTypeFields');
		this.server.create('service', { id: 2, display_id: 2, workspace_id: 8 }, 'withTypeFields');
		await createAndInitializeModel.call(this, {
			state: 'open',
			assets: [{ id: 1 }, { id: 2 }],
			businessServiceIds: [{ id: 1 }, { id: 2 }] // D42 business service IDs as objects
		});
		this.formFields = [];

		await renderComponent();

		// Wait for async D42 business services task to complete
		await waitFor('[data-test-id="service-name"] .btn-link');

		// Click the show more assets button to trigger onShowMoreAssets action
		const showMoreLink = this.element.querySelector('[data-test-id="service-name"] .btn-link');
		assert.ok(showMoreLink, 'Show more assets link is present');

		await click(showMoreLink);

		const modal = this.element.querySelector('.stubbed-mapped-services');
		assert.ok(modal, 'Modal rendered after clicking show more');
			assert.equal(
				modal.getAttribute('data-test-modal-title'),
				this.intl.t('fs.services.list_impacted_business_services'),
				'Modal title uses D42 translation from getter'
			);
			assert.equal(
				modal.getAttribute('data-test-modal-subtitle'),
				this.intl.t('fs.services.list_impacted_business_services_sub_title'),
				'Modal subtitle uses D42 translation from getter'
			);
		});

		test('impactedServicesTitleKey and impactedServicesSubTitleKey getters are evaluated with D42 disabled', async function (assert) {
			const STANDARD_ACCOUNT = {
				custom_translations: { module_names: { department: 'department' } },
				features: ['alert_management', 'service_awareness'],
				isD42Enabled: false,
			};
			stubCurrentAccount(STANDARD_ACCOUNT);

			// Register a stub component for ModuleAms::Services::MappedServices to prevent entire modal rendering
			this.owner.register('template:components/module-ams/services/mapped-services', hbs`<div class="stubbed-mapped-services" data-test-modal-title="{{@modalTitle}}" data-test-modal-subtitle="{{@subTitle}}"></div>`);

			this.server.create('service', { id: 1, display_id: 1, workspace_id: 8 }, 'withTypeFields');
			this.server.create('service', { id: 2, display_id: 2, workspace_id: 8 }, 'withTypeFields');
			await createAndInitializeModel.call(this, { state: 'open', assets: [{ id: 1 }, { id: 2 }] });
			this.formFields = [];

			await renderComponent();

			// Click the show more assets button to trigger onShowMoreAssets action
			const showMoreLink = this.element.querySelector('[data-test-id="service-name"] .btn-link');
			assert.ok(showMoreLink, 'Show more assets link is present');

			await click(showMoreLink);

			const modal = this.element.querySelector('.stubbed-mapped-services');
			assert.ok(modal, 'Modal rendered after clicking show more');
			assert.equal(
				modal.getAttribute('data-test-modal-title'),
				this.intl.t('fs.services.list_impacted_services'),
				'Modal title uses standard translation from getter'
			);
			assert.equal(
				modal.getAttribute('data-test-modal-subtitle'),
				this.intl.t('fs.services.list_impacyed_services_sub_title'),
				'Modal subtitle uses standard translation from getter'
			);
		});


		test('service-health-status label is rendered from store when itom_shm_default_status and D42 are enabled', async function (assert) {
			const WORKSPACE_ID = 8;
			const SERVICE_HEALTH_LABEL = 'Major Outage';
			const HEALTH_RANK = 600;

			const D42_SHM_ACCOUNT = {
				custom_translations: { module_names: { department: 'department' } },
				features: ['alert_management', 'service_awareness'],
				isD42Enabled: true,
				temp_features: ['itom_shm_default_status'],
			};
			stubCurrentAccount(D42_SHM_ACCOUNT);

			// Load asset-types fixture and push into store so HealthStatus finds serviceTypeModel (no asset_types/subtypes call)
			this.server.loadFixtures('asset-types');

			// Seed default service-health-status rows from fixtures (GET /api/_/ams/service-health-statuses)
			this.server.loadFixtures('service-health-statuses');

			// Mock D42 business services with numeric health_status (rank) so HealthStatus looks up by rank
			this.server.get('/api/_/itam/internal/config-items', (schema, request) => {
				const businessappIds = request.queryParams.businessapps?.split(',') || [];
				return {
					businessapps: businessappIds.map((id) => ({
						businessapp_id: parseInt(id, 10),
						name: `Business Service ${id}`,
						app_type: 'Commercial Off the Shelf (COTS)',
						health_status: HEALTH_RANK,
						impact: 'High',
						workspace_id: WORKSPACE_ID,
					})),
				};
			});

			await createAndInitializeModel.call(this, {
				state: 'open',
				assets: [{ id: 1 }, { id: 2 }],
				businessServiceIds: [{ id: 1 }, { id: 2 }],
				workspaceId: WORKSPACE_ID,
			});
			this.formFields = [];

			await renderComponent();

			await waitFor('[data-test-id="service-name"] .btn-link');
			const showMoreLink = this.element.querySelector('[data-test-id="service-name"] .btn-link');
			assert.ok(showMoreLink, 'Show more assets link is present');

			await click(showMoreLink);

			// Wait for modal and service-health-status data; status cell should show label from store
			await waitFor('[data-test-id="status-cell"]', { timeout: 3000 });
			await settled();

			const statusCell = this.element.querySelector('[data-test-id="status-cell"]');
			assert.ok(statusCell, 'Health status cell is rendered');
			assert.equal(
				statusCell.textContent.trim(),
				SERVICE_HEALTH_LABEL,
				'Health status label is rendered from service-health-status store when itom_shm_default_status and D42 are enabled'
			);

		});

		test('renders D42 business service link when exactly one impacted service is present', async function (assert) {
			const D42_ENABLED_ACCOUNT = {
				custom_translations: { module_names: { department: 'department' } },
				features: ['alert_management', 'service_awareness'],
				isD42Enabled: true,
			};
			stubCurrentAccount(D42_ENABLED_ACCOUNT);

			this.server.get('/api/_/itam/internal/config-items', () => {
				return {
					businessapps: [
						{
							businessapp_id: 1,
							name: 'Business Service 1',
							app_type: 'Commercial Off the Shelf (COTS)',
							health_status: 'Healthy',
							impact: 'High'
						}
					]
				};
			});

			this.server.create('service', { id: 1, display_id: 1, workspace_id: 8 }, 'withTypeFields');
			await createAndInitializeModel.call(this, {
				state: 'open',
				assets: [{ id: 1 }],
				businessServiceIds: [{ id: 1 }]
			});

			await renderComponent();
			await waitFor('[data-test-id="service-name"] a.first-name-link');

			const serviceLink = this.element.querySelector('[data-test-id="service-name"] a.first-name-link');
			assert.ok(serviceLink, 'D42 service link is rendered for single impacted service');
			assert.equal(serviceLink.getAttribute('href'), '/itam/core/businessservice/1/', 'D42 business service URL is rendered correctly');
		});

		test('services getServiceWithIds delegates to D42 business-service-details for array response', async function (assert) {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				isD42Enabled: true
			});
			const servicesService = this.owner.lookup('service:services');
			servicesService.currentAccount.isD42Enabled = true;
			assert.true(servicesService.currentAccount.isD42Enabled, 'D42 is enabled on services service account context');

			sinon.stub(servicesService.store, 'query').resolves(['101', '102']);
			sinon.stub(servicesService.getServiceTypes, 'perform').resolves();
			const fetchStub = sinon.stub(window, 'fetch').resolves({
				ok: true,
				json: async () => ({
					businessapps: [
						{
							businessapp_id: 101,
							name: 'Business Service 101',
							app_type: 'COTS',
							health_status: 'Healthy'
						},
						{
							businessapp_id: 102,
							name: 'Business Service 102',
							app_type: 'COTS',
							health_status: 'Healthy'
						}
					]
				})
			});

			const response = await servicesService.getServiceWithIds.perform([1, 2], {
				module_name: 'ams',
				reqType: 'associations',
				forList: 'alerts'
			});

			assert.ok(fetchStub.calledOnce, 'D42 business service details API is invoked');
			assert.true(fetchStub.firstCall.args[0].includes('businessapps=101,102'), 'D42 business service IDs are joined and forwarded');
			assert.equal(response.length, 2, 'Delegated D42 response is returned');
		});

		test('services getD42BusinessServiceDetails returns [] when ids are empty', async function (assert) {
			const servicesService = this.owner.lookup('service:services');
			const response = await servicesService.getD42BusinessServiceDetails.perform('');
			assert.deepEqual(response, [], 'Returns empty array for empty business service IDs');
		});

		test('services getD42BusinessServiceDetails updates existing records and handles fetch failure', async function (assert) {
			assert.expect(6);
			const servicesService = this.owner.lookup('service:services');
			stubCurrentAccount({
				...TEST_ACCOUNT,
				isD42Enabled: true
			});

			servicesService.store.push({
				data: {
					type: 'asset-type',
					id: '11',
					attributes: {
						asset_type_ref_id: 11,
						name: 'service'
					}
				}
			});

			const existing = servicesService.store.createRecord('service', {
				id: '501',
				name: 'Old Name',
				displayId: '501'
			});

			sinon.stub(servicesService.getServiceTypes, 'perform').resolves();
			sinon.stub(window, 'fetch').resolves({
				ok: true,
				json: async () => ({
					businessapps: [
						{
							businessapp_id: 501,
							name: 'Updated Name',
							app_type: 'COTS',
							health_status: 'Healthy',
							is_contains_pii: false,
							is_internet_accessible: false,
							migration_group: 'A'
						}
					]
				})
			});

			const records = await servicesService.getD42BusinessServiceDetails.perform('501');
			assert.equal(records.length, 1, 'One record is returned');
			assert.strictEqual(records[0], existing, 'Existing record is reused and updated');
			assert.equal(existing.name, 'Updated Name', 'Existing record fields are updated');

			window.fetch.restore();
			const failureToastStub = sinon.stub(servicesService, 'showFailureToast');
			const errorSpy = sinon.spy(console, 'error');
			sinon.stub(window, 'fetch').resolves({ ok: false, status: 500 });

			const failedResponse = await servicesService.getD42BusinessServiceDetails.perform('501');
			assert.deepEqual(failedResponse, [], 'Returns empty array on fetch failure');
			assert.true(failureToastStub.calledOnce, 'Failure path shows toast');
			assert.true(errorSpy.calledOnce, 'Failure path logs error');
		});

		test('services transformD42Response returns [] for invalid businessapps payload', function (assert) {
			const servicesService = this.owner.lookup('service:services');
			const response = servicesService.transformD42Response({ businessapps: null });
			assert.deepEqual(response, [], 'Returns empty array when businessapps payload is invalid');
		});
	}
);
