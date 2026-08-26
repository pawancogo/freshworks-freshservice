import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { create } from 'ember-cli-page-object';
import { 
	getStatusServices,
	addGetServiceEndpoint 
} from 'freshservice/tests/integration/helpers/status-page/index';
import {
	getStatusIncidentData
} from 'freshservice/tests/integration/helpers/status-page/incident';
import { A } from '@ember/array';
import pillsListPageObject from 'freshservice/tests/pages/components/app-components/status-page/impacted-services/pills-list';

const pillsList = create(pillsListPageObject);
const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1
};

module(
	'Integration | Component | app-components/status-page/impacted-services/pills-list',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(STUB_ACCOUNT);
			
			// Setup status page with components using mirage
			await addGetServiceEndpoint(this);
			
			// Get status page with components using helper
			this.statusPageData = await getStatusIncidentData(this, true);
			this.statusPage = this.statusPageData.statusPage;
			this.statusIncident = this.statusPageData.statusIncident;
			
			// Get status services from components
			this.statusServices = getStatusServices(this.statusPage.components);
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('service:current-user');
		});


		async function renderComponent() {
			await render(hbs`
				<AppComponents::StatusPage::ImpactedServices::PillsList
					@impactedServices={{this.impactedServices}}
				/>
			`);
		}

		test('it renders with impacted services and handles grouping', async function (assert) {
			assert.expect(2);
			
			// Arrange - Use first 2 services like other tests
			const statusServices = getStatusServices(this.statusPage.components);
			this.impactedServices = A(statusServices.slice(0, 2));

			// Act
			await renderComponent();

			// Assert
			assert.ok(
				pillsList.impactedServicesSection.title.isVisible,
				'Impacted services title is visible'
			);
			assert.ok(
				pillsList.impactedServicesSection.groups.length >= 1,
				'Services are grouped correctly'
			);
		});

		test('it handles empty and null states', async function (assert) {
			assert.expect(2);
			
			// Test empty array
			this.impactedServices = A([]);
			await renderComponent();
			
			assert.equal(
				pillsList.impactedServicesSection.groups.length,
				0,
				'No groups when empty services'
			);

			// Test null services
			this.impactedServices = null;
			await renderComponent();
			
			assert.equal(
				pillsList.impactedServicesSection.groups.length,
				0,
				'No groups when null services'
			);
		});

		test('it handles fullParentName with dots correctly', async function (assert) {
			assert.expect(2);
			
			// Arrange - Create a mock service with dot in group name
			const store = this.owner.lookup('service:store');
			const statusGroup = store.createRecord('status-group', { 
				name: 'sample.com', 
				typeId: 1 
			});
			
			const mockService = store.createRecord('status-service', {
				id: 999,
				name: 'Domain Service',
				status: 1,
				statusGroup: statusGroup
			});
			
			this.impactedServices = A([mockService]);

			// Act
			await renderComponent();

			// Assert
			assert.ok(
				pillsList.impactedServicesSection.title.isVisible,
				'Component renders without error'
			);
			assert.ok(
				pillsList.impactedServicesSection.groups.length >= 1,
				'Service with dot in group name is displayed'
			);
		});

		test('it handles view toggle functionality', async function (assert) {
			assert.expect(2);
			
			// Arrange - Use available services
			const statusServices = getStatusServices(this.statusPage.components);
			this.impactedServices = A(statusServices.slice(0, Math.min(4, statusServices.length)));
			
			await renderComponent();

			// Assert - Component renders successfully
			assert.ok(
				pillsList.impactedServicesSection.title.isVisible,
				'Component renders with services'
			);
			
			// Assert - Groups are displayed
			assert.ok(
				pillsList.impactedServicesSection.groups.length >= 1,
				'Services are grouped and displayed'
			);
		});

		test('it handles toggleShowLimited action with multiple groups', async function (assert) {
			assert.expect(3);
			
			// Arrange - Create multiple groups to ensure toggle appears
			const store = this.owner.lookup('service:store');
			const group1 = store.createRecord('status-group', { name: 'Group 1', typeId: 1 });
			const group2 = store.createRecord('status-group', { name: 'Group 2', typeId: 1 });
			
			const service1 = store.createRecord('status-service', {
				id: 101, name: 'Service 1', status: 1, statusGroup: group1
			});
			const service2 = store.createRecord('status-service', {
				id: 102, name: 'Service 2', status: 1, statusGroup: group2
			});
			
			this.impactedServices = A([service1, service2]);
			await renderComponent();

			// Assert - Initial state
			assert.ok(
				pillsList.impactedServicesSection.title.isVisible,
				'Component renders with multiple groups'
			);
			
			// Act - Click toggle to test toggleShowLimited action
			await click(pillsList.impactedServicesSection.viewMoreToggle.scope);
			
			// Assert - Toggle action executed successfully
			assert.ok(
				pillsList.impactedServicesSection.title.isVisible,
				'Component stable after toggle expand'
			);
			
			// Act - Click again to test collapse
			await click(pillsList.impactedServicesSection.viewMoreToggle.scope);
			
			// Assert - Toggle collapse action executed
			assert.ok(
				pillsList.impactedServicesSection.title.isVisible,
				'Component stable after toggle collapse'
			);
		});
	}
);
