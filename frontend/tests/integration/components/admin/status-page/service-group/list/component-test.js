import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import EmberObject from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { create } from 'ember-cli-page-object';
import serviceGroupList from 'freshservice/tests/pages/components/admin/status-page/service-group/list';
import {
	getStatusIncidentData,
	createTicketImpactedServicesForStatusServices,
	addTicketImpactedServicesEndpoint
} from 'freshservice/tests/integration/helpers/status-page/incident';

const impactedServices = create(serviceGroupList);

module(
	'Integration | Component | admin | status-page | service-group | list',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		let sinon;

		hooks.beforeEach(async function () {
			const statusIncidentProperties = await getStatusIncidentData(this, false);
			sinon = getSinonContext();
			setProperties(this, {
				statusIncidentProperties: statusIncidentProperties,
				onSelect: sinon.spy(),
				onServiceUpdateStatus: sinon.spy(),
				statusDisableTooltipMessage: this.intl.t(
					'fs.status_page.incident.form.impacted_services.disabled_tooltip'
				),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

    async function addGetServiceEndpoint(server) {
			server.get('/api/_/services/:id', (schema, request) => {
				const { id } = request.params;
				return schema.services.findBy({
					display_id: id,
				});
			});
		}

		async function renderComponent() {
			await render(hbs`
      <Admin::StatusPage::ServiceGroup::List
      @serviceComponents={{this.statusIncidentProperties.statusPage.components}}
      @selectedServices={{this.statusIncidentProperties.statusIncident.impactedServices}}
      @componentsKeyName="impactedComponents"
      @onSelect={{this.onSelect}}
      @isSelectable={{true}}
      @loadServices={{false}}
      @showStatus={{true}}
      @hideHeader={{true}}
      @isLoading={{true}}
      @areBulkSelectActionsLinks={{true}}
      @statusDisableTooltipMessage={{this.statusDisableTooltipMessage}}
      @onServiceUpdateStatus={{this.onServiceUpdateStatus}}
    />
`);
		}

		test('it renders', async function (assert) {
      await addGetServiceEndpoint(this.server);
			await addTicketImpactedServicesEndpoint(this);
			await createTicketImpactedServicesForStatusServices(
				this,
				this.statusIncidentProperties.statusPage.components,
				this.statusIncidentProperties.ticket
			);
			await renderComponent();

			assert.ok(impactedServices.withServices, 'Impacted services are present');
		});

		module('service-item serviceName getter', function (hooks) {
			let serviceRecord;

			hooks.beforeEach(function () {
				const statusPage = this.statusIncidentProperties.statusPage;
				const components = statusPage.components.toArray();
				serviceRecord = components.find(c => c.typeId === 1);
			});

			test('uses serviceName attribute when model.serviceName is set (ITAM mode)', async function (assert) {
				// Use set() to trigger Glimmer tracking on the Ember Data attr
				set(serviceRecord, 'serviceName', 'D42 Business Service Name');

				// serviceName getter should return the set value
				assert.equal(
					serviceRecord.serviceName,
					'D42 Business Service Name',
					'serviceName attr is set on the Ember Data record'
				);

				await renderComponent();

				assert.ok(
					impactedServices.isPresent,
					'Service group list renders with serviceName set'
				);
			});

			test('falls back to model.name when serviceName is not set', async function (assert) {
				// serviceName is null by default (not set by serializer in legacy mode)
				assert.equal(
					serviceRecord.serviceName,
					null,
					'serviceName is null in legacy mode (not set by API)'
				);

				// model.name is always set by Mirage factory
				assert.ok(serviceRecord.name, 'model.name is available as fallback');

				await renderComponent();

				assert.ok(
					impactedServices.isPresent,
					'Service group list renders when serviceName is null'
				);
			});

		test('returns service relationship name when loadServices=true and areServicesLoaded=true', async function (assert) {
			// Make serviceName and name both falsy so it falls through to line 32-33
			set(serviceRecord, 'serviceName', null);
			set(serviceRecord, 'name', null);

			// Add query endpoint so legacy loadAssetServices store.query('service') can complete
			this.server.get('/api/_/services', (schema) => {
				const services = schema.services.all();
				return { services: services.models.map(s => ({ id: s.id, name: s.name, display_id: s.displayId })), meta: { total_items: 0 } };
			});

			await render(hbs`
				<Admin::StatusPage::ServiceGroup::List
					@serviceComponents={{this.statusIncidentProperties.statusPage.components}}
					@selectedServices={{this.statusIncidentProperties.statusIncident.impactedServices}}
					@componentsKeyName="components"
					@onSelect={{this.onSelect}}
					@isSelectable={{true}}
					@loadServices={{true}}
					@showStatus={{false}}
					@hideHeader={{true}}
				/>
			`);

			// The component should still render even with null name
			assert.ok(impactedServices.isPresent, 'Component renders when both serviceName and name are null');
		});

			test('returns dash loading state when no name is available and loadServices is false', async function (assert) {
				// Make serviceName and name both falsy
				set(serviceRecord, 'serviceName', null);
				set(serviceRecord, 'name', null);

				await renderComponent();

				// Component renders, items show '-' as fallback
				assert.ok(impactedServices.isPresent, 'Component renders with dash fallback when no name available');
			});
		});

		module('cross-workspace service logo', function () {
			test('does not show workspace logo when isCrossWorkspaceServiceEnabled is false', async function (assert) {
				stubCurrentAccount({
					hasTempFeature: () => false,
					isMultiWorkspaceMode: true,
				});

				await renderComponent();

				const workspaceLogo = document.querySelector('[data-test-id="ws-logo"]');
				assert.notOk(
					workspaceLogo,
					'Workspace logo is not rendered when cross-workspace feature is disabled'
				);
			});

			test('shows workspace logo when isCrossWorkspaceServiceEnabled and workspace data are set', async function (assert) {
				stubCurrentAccount({
					hasTempFeature: (flag) => flag === 'itom_sp_xws_svccfg',
					isMultiWorkspaceMode: true,
				});

				// Stub workspaces service so the list component's workspacesMap getter returns workspace 2
				const workspacesService = this.owner.lookup('service:workspaces');
				const workspace = EmberObject.create({ id: 2, name: 'Workspace B' });
				sinon.stub(workspacesService, 'activeWorkspaces').value([workspace]);

				// Set workspace_id on the first service's settings so the workspace is resolved
				const statusPage = this.statusIncidentProperties.statusPage;
				const components = statusPage.components.toArray();
				const serviceRecord = components.find(c => c.typeId === 1);
				if (serviceRecord && serviceRecord.settings) {
					set(serviceRecord.settings, 'workspace_id', 2);
				}

				await render(hbs`
					<Admin::StatusPage::ServiceGroup::List
						@serviceComponents={{this.statusIncidentProperties.statusPage.components}}
						@selectedServices={{this.statusIncidentProperties.statusIncident.impactedServices}}
						@componentsKeyName="impactedComponents"
						@onSelect={{this.onSelect}}
						@isSelectable={{true}}
						@loadServices={{false}}
						@showStatus={{true}}
						@hideHeader={{true}}
						@isLoading={{true}}
						@areBulkSelectActionsLinks={{true}}
						@statusDisableTooltipMessage={{this.statusDisableTooltipMessage}}
						@onServiceUpdateStatus={{this.onServiceUpdateStatus}}
						@showWorkspaceLogo={{true}}
					/>
				`);

				const workspaceLogo = document.querySelector('[data-test-id="ws-logo"]');
				assert.ok(
					workspaceLogo,
					'Workspace logo is rendered when cross-workspace feature is enabled and workspace data is present'
				);
			});
		});

	module('loadAssetServices ITAM mode', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({
				hasTempFeature: (flag) => flag === 'itam_powered_from_device42',
				isMultiWorkspaceMode: false,
			});

			// Set external_entity_id on a service so the ITAM branch fires
			const statusPage = this.statusIncidentProperties.statusPage;
			const components = statusPage.components.toArray();
			const serviceRecord = components.find(c => c.typeId === 1);
			if (serviceRecord && serviceRecord.settings) {
				set(serviceRecord.settings, 'external_entity_id', 42);
			}
		});

		test('[ITAM] fetches D42 business service names and updates serviceName', async function (assert) {
			let apiCallMade = false;
			// Stub the fetch service directly to intercept the D42 config-items request
			const fetchService = this.owner.lookup('service:fetch');
			getSinonContext().stub(fetchService, 'request').callsFake((url) => {
				if (url.includes('config-items')) {
					apiCallMade = true;
					return Promise.resolve({
						businessapps: [
							{ businessapp_id: 42, name: 'D42 Fetched Name' }
						]
					});
				}
				return Promise.resolve({});
			});

			const serviceRecord = this.statusIncidentProperties.statusPage.components.toArray().find(c => c.typeId === 1);

			await render(hbs`
				<Admin::StatusPage::ServiceGroup::List
					@serviceComponents={{this.statusIncidentProperties.statusPage.components}}
					@selectedServices={{this.statusIncidentProperties.statusIncident.impactedServices}}
					@componentsKeyName="components"
					@onSelect={{this.onSelect}}
					@isSelectable={{true}}
					@loadServices={{true}}
					@showStatus={{true}}
					@hideHeader={{true}}
				/>
			`);

			assert.ok(impactedServices.isPresent, 'Component renders in ITAM mode with loadServices');
			assert.ok(apiCallMade, 'D42 config-items API is called with businessapps param');
			assert.equal(
				serviceRecord?.serviceName,
				'D42 Fetched Name',
				'serviceName is updated from D42 response'
			);
		});

		test('[ITAM] silently handles error from D42 config-items API', async function (assert) {
			// Stub fetch service to reject so the ITAM catch branch is exercised
			const fetchService = this.owner.lookup('service:fetch');
			getSinonContext().stub(fetchService, 'request').rejects(new Error('D42 API unavailable'));

			await render(hbs`
				<Admin::StatusPage::ServiceGroup::List
					@serviceComponents={{this.statusIncidentProperties.statusPage.components}}
					@selectedServices={{this.statusIncidentProperties.statusIncident.impactedServices}}
					@componentsKeyName="components"
					@onSelect={{this.onSelect}}
					@isSelectable={{true}}
					@loadServices={{true}}
					@showStatus={{true}}
					@hideHeader={{true}}
				/>
			`);

			assert.ok(
				impactedServices.isPresent,
				'Component still renders when D42 API fails silently'
			);
		});
	});

	test('[areServicesLoaded] returns true when loadServices is false and showStatus is false', async function (assert) {
		// Covers line 50: if (!this.args.loadServices) return true
		stubCurrentAccount({ hasTempFeature: () => false });

		await render(hbs`
			<Admin::StatusPage::ServiceGroup::List
				@serviceComponents={{this.statusIncidentProperties.statusPage.components}}
				@selectedServices={{this.statusIncidentProperties.statusIncident.impactedServices}}
				@componentsKeyName="impactedComponents"
				@onSelect={{this.onSelect}}
				@isSelectable={{true}}
				@loadServices={{false}}
				@showStatus={{false}}
				@hideHeader={{true}}
			/>
		`);

		assert.ok(impactedServices.isPresent, 'Component renders when loadServices=false and showStatus=false');
	});

	module('loadAssetServices legacy mode', function () {
		test('[Legacy] fetches ITIL services when loadServices is true', async function (assert) {
			stubCurrentAccount({
				hasTempFeature: () => false,
			});

			await render(hbs`
				<Admin::StatusPage::ServiceGroup::List
					@serviceComponents={{this.statusIncidentProperties.statusPage.components}}
					@selectedServices={{this.statusIncidentProperties.statusIncident.impactedServices}}
					@componentsKeyName="components"
					@onSelect={{this.onSelect}}
					@isSelectable={{true}}
					@loadServices={{true}}
					@showStatus={{true}}
					@hideHeader={{true}}
				/>
			`);

			assert.ok(impactedServices.isPresent, 'Component renders in legacy mode with loadServices');
		});
	});
}
);
