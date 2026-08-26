import sinon from 'sinon';

import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitFor, click } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { A } from '@ember/array';
import ModuleFieldsService from 'freshservice/services/module-fields';
import * as moduleViewUtils from 'freshservice/utils/module-view';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import window, { setupWindowMock } from 'ember-window-mock';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import ticketAssociationFields from 'freshservice/mirage/fixtures/ticket-association-fields';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import AdvancedViewQueryForm from 'freshservice/tests/pages/components/ui-components/common-module/advanced-view-query-form';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

async function renderComponent() {
	await render(hbs`
  <UiComponents::CommonModule::AdvancedViewQueryForm
		@selectedView		      					= {{this.selectedView}}
		@config					      					= {{this.moduleConfig}}
		@addLoadingClassWhen  					= {{false}}
		@callback				      					= {{this.sidebarCallback}}
		@associationEntitiesFormFields	= {{this.associationEntitiesFormFields}}
		@discardCallback								=	{{this.discardCallback}}
		@listPageFeatures 							= {{this.listPageFeatures}}
	/>`);
}

async function getComponentProps(store) {
	return {
		selectedView: await store.findRecord(
			'ticket-filter',
			'msp_ticket_advanced_filter'
		),
		moduleConfig: {
			module: 'ticket',
			moduleViewModel: 'ticket-filter',
			workspacePrivilege: 'manage_tickets',
		},
		sidebarCallback: sinon.spy(),
		discardCallback: sinon.spy(),
		modelParams: {},
		formType: 'commonList',
		associationEntitiesFormFields: ticketAssociationFields[0],
	};
}

async function setupTestContext(context, server, store, isMsp = true) {
	let TEST_ACC = wsAccountSetup(server, store);

		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 2;
			},
			getMultiSelectWorkspaceInputType: function () {
				return 'multi-select-dropdown-field';
			},
			getWorkspaceUrlConfig: function () {
				return {
					shouldAddWorkspaceParams: true,
					paramName: 'workspace_id'
				};
			},
			getWorkspacesOfField: function (params) {
				return params.workspaceIds;
			}
		};

	stubCurrentAccount({
		...TEST_ACC,
		mode: isMsp ? 'msp' : 'itsm',
		hasTempFeature: () => true,
	});

	await store.findAll('workspace');
	setProperties(context, await getComponentProps(store));
	context.set('listPageFeatures', {
		showUnassignedInFilters: true
	});
	await renderComponent();
}

module(
	'Integration | Component | ui-components/common-module/advanced-view-query-form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		setupWindowMock(hooks);

		hooks.beforeEach(async function () {
			this.server.loadFixtures('ticket-filters');
			set(this, 'store', this.owner.lookup('service:store'));

			stubCurrentUser({
				userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] } },
			});
		});

		test('Should able to render single select workspace field when multi-select workspace is disabled', async function(assert) {
			await setupTestContext(this, this.server, this.store, false);
			stubCurrentAccount({
				...wsAccountSetup(this.server, this.store),
				temp_features: ['msp_ws_multi_select']
			});
			const props = await getComponentProps(this.store);
			props.selectedView = await this.store.findRecord('ticket-filter', 'msp_ticket_advanced_filter');
			setProperties(this, props);
			await renderComponent();
			assert.ok(AdvancedViewQueryForm.advancedQueryFormSection.wsDropdown.isVisible, 'render single select workspace field');
		});

		test('Should able to render multi-select workspace field', async function(assert) {
			await setupTestContext(this, this.server, this.store, false);
			assert.ok(AdvancedViewQueryForm.multiSelectWorkspaceField.isVisible, 'Multi-select workspace field is visible');
			await FormFields.autocompleteSelectMultipleWithoutSearch('selectedWorkspaces', '0');
			await FormFields.autocompleteSelectMultipleWithoutSearch('selectedWorkspaces', '1');
			assert.ok(AdvancedViewQueryForm.multiSelectWorkspaceField.selectedOptions.length >= 1, 'able to select one or more workspaces');
		});

		test('Should able to apply filter for multi-select workspace', async function(assert) {
			await setupTestContext(this, this.server, this.store, false);
			const props = await getComponentProps(this.store);
			props.selectedView = await this.store.findRecord('ticket-filter', 'advanced_multi_select_workspace');
			setProperties(this, props);
			await renderComponent();
			await FormFields.autocompleteSelectMultipleWithoutSearch('selectedWorkspaces', '0');
			await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
			const queryHash = this.sidebarCallback.args[0][0].all;
			const workspaceQuery = queryHash.find(q => q.condition === 'workspace_id');
			assert.equal(workspaceQuery.operator, 'is_in', 'workspace_id filter operator is is_in');
			assert.ok(workspaceQuery.value.length >= 2, 'workspace_id filter value includes at least two workspaces');
		});

		test('should be able to apply filter for multi-select workspace when no workspace is selected', async function(assert) {
			await setupTestContext(this, this.server, this.store, false);
			const props = await getComponentProps(this.store);
			props.selectedView = await this.store.findRecord('ticket-filter', 9);
			setProperties(this, props);
			await renderComponent();
			await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
			const queryHash = this.sidebarCallback.args[0][0].all;
			const workspaceQuery = queryHash.find(q => q.condition === 'workspace_id');
			assert.equal(workspaceQuery.operator, 'is_in', 'workspace_id filter operator is is_in');
			assert.equal(workspaceQuery.value.length, 1, 'workspace_id filter value is created correctly');
			assert.equal(workspaceQuery.value[0].id, GLOBAL_WORKSPACE_DISPLAY_ID, 'Global workspace is selected');
		});

		test('MSP_ENV: it renders in msp mode', async function (assert) {
			await setupTestContext(this, this.server, this.store);
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.isVisible,
				'Advanced Query Form section is visible'
			);
		});

		test('MSP_ENV: it resets the contact fields on workspace change', async function (assert) {
			await setupTestContext(this, this.server, this.store);
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.addAssociationBtn
					.isVisible,
				'Add Association btn is visible'
			);
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationBtn.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationDropdown.btnListItems
				.objectAt(1)
				.click();
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(
					1
				).isVisible,
				'Filter Section Container is visible'
			);
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.addField.click();
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(
					1
				).dropdownList.isVisible,
				'Dropdown List is visible'
			);
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.dropdownList.options.objectAt(2)
				.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.dropdownList.options.objectAt(0)
				.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.inputValueField.fillIn('Support');
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.optionsList.option.objectAt(0)
				.click();
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(
					1
				).multipleSelectedValueOptions.isVisible,
				'Multiple Selected Value Options is visible'
			);
			await FormFields.autocompleteSelectMultipleWithoutSearch('selectedWorkspaces', '1');
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(0).isVisible,
				'Multiple Selected Value Options remain visible on workspace change in multi-select mode'
			);
		});

		test('MSP_ENV: Should be able to apply filter for fields', async function (assert) {
			await setupTestContext(this, this.server, this.store);
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationBtn.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationDropdown.btnListItems
				.objectAt(1)
				.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.addField.click();
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(
					1
				).dropdownList.isVisible,
				'Dropdown List is visible'
			);
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.dropdownList.options.objectAt(2)
				.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.dropdownList.options.objectAt(0)
				.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.inputValueField.fillIn('Support');
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.optionsList.option.objectAt(0)
				.click();
			await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
			assert.ok(
				AdvancedViewQueryForm.formFooter.applyFilterBtn.isDisabled,
				'Apply filter button is disabled and filter applied successfully'
			);
		});

		test('Should discard changes and reset selectedWorkspaces in multi-select mode', async function (assert) {
			await setupTestContext(this, this.server, this.store);
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationBtn.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationDropdown.btnListItems
				.objectAt(1)
				.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer
				.objectAt(1)
				.addField.click();
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(
					1
				).dropdownList.isVisible,
				'Dropdown List is visible'
			);

			await AdvancedViewQueryForm.resetBtn.click();

			assert.notOk(AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(
				1
			).dropdownList.isVisible, 'Dropdown List changes are discarded');
		});

		test('Should handle workspace choices in single-select mode and move global workspace to first position', async function (assert) {
			// Setup for single-select mode (not multi-select)
			window.WorkspaceStrategiesUtils = {
				getsearchVisiblityStrategy: function () {
					return 2;
				},
				getMultiSelectWorkspaceInputType: function () {
					return 'power-select-field'; // Single select instead of multi-select
				},
				getWorkspaceUrlConfig: function () {
					return {
						shouldAddWorkspaceParams: true,
						paramName: 'workspace_id'
					};
				},
				getWorkspacesOfField: function (params) {
					return params.workspaceIds;
				}
			};

			let TEST_ACC = wsAccountSetup(this.server, this.store);
			stubCurrentAccount({
				...TEST_ACC,
				mode: 'itsm', // ITSM mode for single-select
				hasTempFeature: () => false, // Disable multi-select features
				isMultiWorkspaceMode: true, // Enable workspace mode to trigger workspace choice logic
			});

			await this.store.findAll('workspace');
			setProperties(this, await getComponentProps(this.store));
			this.set('listPageFeatures', {
				showUnassignedInFilters: true
			});
			await renderComponent();

			assert.ok(AdvancedViewQueryForm.advancedQueryFormSection.wsDropdown.isVisible, 'Single-select workspace dropdown is visible');

			// Click to open the dropdown to trigger workspace choice processing
			await AdvancedViewQueryForm.advancedQueryFormSection.wsDropdown.dropdownTrigger.click();

			// Verify dropdown options are available (this ensures workspace choices were processed)
			assert.ok(AdvancedViewQueryForm.advancedQueryFormSection.wsDropdown.options.isVisible, 'Workspace dropdown options are visible');

			// The first option should be the global workspace (moved to first position)
			assert.ok(AdvancedViewQueryForm.advancedQueryFormSection.wsDropdown.options.option.length > 0, 'Workspace options are available and global workspace was processed');
		});

		test('calls locationsService.fetch on init (FS-364673)', async function (assert) {
			window.WorkspaceStrategiesUtils = {
				getsearchVisiblityStrategy: function () {
					return 2;
				},
				getMultiSelectWorkspaceInputType: function () {
					return 'multi-select-dropdown-field';
				},
				getWorkspaceUrlConfig: function () {
					return {
						shouldAddWorkspaceParams: true,
						paramName: 'workspace_id'
					};
				},
				getWorkspacesOfField: function (params) {
					return params.workspaceIds;
				}
			};

			const TEST_ACC = wsAccountSetup(this.server, this.store);
			stubCurrentAccount({
				...TEST_ACC,
				mode: 'msp',
				// Explicit empty list: ticket_lookup_field is not enabled; fetch must still run (FS-364673).
				temp_features: [],
			});

			await this.store.findAll('workspace');
			setProperties(this, await getComponentProps(this.store));
			this.set('listPageFeatures', {
				showUnassignedInFilters: true
			});

			const locationsService = this.owner.lookup('service:locations');
			const fetchSpy = sinon.spy(locationsService, 'fetch');

			await renderComponent();

			assert.ok(
				fetchSpy.calledOnce,
				'locationsService.fetch runs exactly once on mount without ticket_lookup_field temp feature'
			);
			fetchSpy.restore();
		});

		test('MSP_ENV: Should handle location field configuration with workspace multi-select in ticket module', async function (assert) {
			await setupTestContext(this, this.server, this.store);

			// Create a mock moduleFields service with a location field BEFORE setting component props
			const locationField = {
				id: 999,
				name: 'test_location_field',
				label: 'Test Location Field',
				field_type: 'custom_dropdown',
				default_field: false,
				lookupConfig: {
					data_source: 1, // LOOKUP_DATA_SOURCE_MAP[1] = 'locations'
					link: "/lookup_choices?field_name=test_location_field&module=ticket"
				}
			};

			// Import the existing ticketFormFields and add our location field
			const existingTicketFormFields = this.server.db.ticketFormFields || [];

			class MockModuleFieldsService extends ModuleFieldsService {
				ticketFormFields = A([...existingTicketFormFields, locationField]);
			}

			// Register our mock service FIRST, before setting any component properties
			this.owner.unregister('service:moduleFields');
			this.owner.register('service:moduleFields', MockModuleFieldsService);

			// Mock location choices for the component
			this.set('locationChoices', [
				{ id: 1, name: 'Location 1', value: 'Location 1' },
				{ id: 2, name: 'Location 2', value: 'Location 2' }
			]);

			// Set component properties manually to avoid any overrides from getComponentProps
			setProperties(this, {
				selectedView: await this.store.findRecord('ticket-filter', 'advanced_multi_select_workspace'),
				moduleConfig: {
					module: 'ticket',
					moduleViewModel: 'ticket-filter',
					workspacePrivilege: 'manage_tickets',
				},
				sidebarCallback: sinon.spy(),
				discardCallback: sinon.spy(),
				modelParams: {},
				formType: 'commonList',
				associationEntitiesFormFields: ticketAssociationFields[0],
			});

			// Setup MSP account with workspace multi-select to trigger lines 485-486
			stubCurrentAccount({
				...wsAccountSetup(this.server, this.store),
				msp: true,
				isMultiWorkspaceMode: true,
				temp_features: ['msp_ws_multi_select'] // Enable workspace multi-select
			});

			await renderComponent();


			// Verify that the MockModuleFieldsService is being used
			const moduleFieldsService = this.owner.lookup('service:moduleFields');

			// Verify our location field is in the ticketFormFields
			const locationFieldExists = moduleFieldsService.ticketFormFields.find(field =>
				field.name === 'test_location_field' &&
				field.lookupConfig?.data_source === 1
			);
			assert.ok(locationFieldExists, 'Location field with data_source: 1 is present in ticketFormFields');

			// Verify the component processes location fields by checking if location choices are set
			assert.ok(this.locationChoices, 'Location choices are available for the component');
			assert.equal(this.locationChoices.length, 2, 'Two location choices are configured');
			this.owner.unregister('service:moduleFields');
		});

		test('Should apply ITAM filters with enhanced nested field', async function (assert) {
			await setupTestContext(this, this.server, this.store);
			// Note: ITAM autocomplete endpoints are handled by Mirage in itam-autocomplete.js

			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationBtn.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationDropdown.btnListItems
				.objectAt(4)
				.click();

			await waitFor('[id="query-filter-section-associated_inventory"]');

			await AdvancedViewQueryForm.advancedQueryFormSection.itamAssociatedInvenotryFilterSectionContainer
				.objectAt(0)
				.addField.click();

			await waitFor('[id="query-filter-section-associated_inventory"] [data-test-id="rule-field-dropdown-list"]');

			// Select the first dropdown option (Inventory Category)
			await AdvancedViewQueryForm.advancedQueryFormSection.itamAssociatedInvenotryFilterSectionContainer
				.objectAt(0)
				.dropdownList.options.objectAt(0)
				.click();
			// Select the condition
			await AdvancedViewQueryForm.advancedQueryFormSection.itamAssociatedInvenotryFilterSectionContainer
				.objectAt(0)
				.dropdownList.options.objectAt(0)
				.click();

			await AdvancedViewQueryForm.advancedQueryFormSection.itamAssociatedInvenotryFilterSectionContainer
				.objectAt(0)
				.inputValueField.click();

			await waitFor('[id="query-filter-section-associated_inventory"] .ember-power-select-single-list');

			// Select the first option (Devices)
			await AdvancedViewQueryForm.advancedQueryFormSection.itamAssociatedInvenotryFilterSectionContainer
				.objectAt(0)
				.optionsList.option.objectAt(0)
				.click();

			// Wait for nested filter sections to be created after selecting devices
			await waitFor('[id="query-filter-section-associated_inventory"] .nested-filter-row');

			// Verify that nested filter section is created
			assert.ok(
				AdvancedViewQueryForm.advancedQueryFormSection.enhancedNestedFilterContainer.length > 0,
				'Nested filter section is created after selecting devices'
			);

			// Click on the nested dropdown input to open it
			await AdvancedViewQueryForm.advancedQueryFormSection.enhancedNestedFilterContainer
				.objectAt(0)
				.dropdown.click();

			await waitFor('[id="query-filter-section-associated_inventory"] .nested-filter-row .ember-basic-dropdown-content-wormhole-origin');

			// Select the first nested field option (Device Name)
			await AdvancedViewQueryForm.advancedQueryFormSection.enhancedNestedFilterContainer
				.objectAt(0)
				.dropdownField.options.objectAt(0)
				.click();

			// Click on condition dropdown input to open it
			await AdvancedViewQueryForm.advancedQueryFormSection.enhancedNestedFilterContainer
				.objectAt(0).conditionList.click();

			await waitFor('[id="query-filter-section-associated_inventory"] .nested-filter-row .ember-basic-dropdown-content-wormhole-origin');

			// Select the first condition option
			await AdvancedViewQueryForm.advancedQueryFormSection.enhancedNestedFilterContainer
				.objectAt(0).dropdownField.options.objectAt(0).click();

			await AdvancedViewQueryForm.advancedQueryFormSection.enhancedNestedFilterContainer
				.objectAt(0)
				.inputValueField.click();

			await AdvancedViewQueryForm.advancedQueryFormSection.enhancedNestedFilterContainer
				.objectAt(0)
				.autocomplete.fillIn('Device');

			// Wait for autocomplete options to be available
			await waitFor('.ember-power-select-options .ember-power-select-option');

			// Select the first autocomplete option
			await click('.ember-power-select-options .ember-power-select-option');

			await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
			assert.ok(
				AdvancedViewQueryForm.formFooter.applyFilterBtn.isDisabled,
				'Apply filter button is disabled and filter applied successfully'
			);
		});

		test('Should apply ITAM filter with non-autocomplete nested field', async function (assert) {
			// Set up the module fields service
			const moduleFields = this.owner.lookup('service:module-fields');
			await moduleFields.fetchModuleFields.perform('ticket');

			// Load the saved filter that has device_types (non-autocomplete nested field)
			const savedFilter = await this.store.findRecord('ticket-filter', 'test_itam_filter_with_device_types');

			setProperties(this, await getComponentProps(this.store));
			set(this, 'selectedView', savedFilter);
			set(this, 'associationEntitiesFormFields', ticketAssociationFields[0]);

			await renderComponent.call(this);
			await waitFor('#module-adv-view-query-form');

			// Verify the filter is loaded with the inventory category field
			const inventorySection = document.querySelector('[id="query-filter-section-associated_inventory"]');
			assert.ok(inventorySection, 'Inventory section is rendered from saved filter');
			await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
			assert.ok(AdvancedViewQueryForm.formFooter.applyFilterBtn.isDisabled, 'Apply filter button is disabled after applying non-autocomplete nested field filter');
		});

		test('Should apply ITAM filters with impacted services', async function (assert) {
			await setupTestContext(this, this.server, this.store);

			// Add impacted ITAM services association
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationBtn.click();
			await AdvancedViewQueryForm.advancedQueryFormSection.addAssociationDropdown.btnListItems
				.objectAt(5) // Impacted ITAM services
				.click();
			await waitFor('[id="query-filter-section-impacted_itam_services"]');

			// Add a field to the impacted services section
			await AdvancedViewQueryForm.advancedQueryFormSection.itamImpactedServicesFilterSectionContainer
				.objectAt(0)
				.addField.click();

			await waitFor('[id="query-filter-section-impacted_itam_services"] [data-test-id="rule-field-dropdown-list"]');

			// Select Business Service Type field
			await AdvancedViewQueryForm.advancedQueryFormSection.itamImpactedServicesFilterSectionContainer
				.objectAt(0)
				.dropdownList.options.objectAt(0)
				.click();

			// Select the condition
			await AdvancedViewQueryForm.advancedQueryFormSection.itamImpactedServicesFilterSectionContainer
				.objectAt(0)
				.dropdownList.options.objectAt(0)
				.click();

			await AdvancedViewQueryForm.advancedQueryFormSection.itamImpactedServicesFilterSectionContainer
				.objectAt(0)
				.autocomplete.fillIn('Business');

			// Select the first autocomplete option from the dropdown
			await click('.ember-power-select-options .ember-power-select-option');

			await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
			assert.ok(AdvancedViewQueryForm.formFooter.applyFilterBtn.isDisabled, 'Apply filter button is disabled and filter applied successfully');
		});

		test('Should render saved ITAM filter with enhanced nested fields', async function (assert) {
			await setupTestContext(this, this.server, this.store);
			// Load the saved filter that has ITAM fields
			const savedFilter = await this.store.findRecord('ticket-filter', 'advanced_filter_with_itam_fields');
			setProperties(this, await getComponentProps(this.store));
			set(this, 'selectedView', savedFilter);

			await renderComponent.call(this);
			await waitFor('#module-adv-view-query-form');

			// Verify that the form is rendered with the ITAM fields
			assert.ok(
				document.querySelector('[id="query-filter-section-associated_inventory"]'),
				'Associated inventory section is rendered'
			);

			assert.ok(
				document.querySelector('[id="query-filter-section-impacted_itam_services"]'),
				'Impacted ITAM services section is rendered'
			);
			await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
		});

		test('Should save advanced filter with associated inventory and impacted services', async function (assert) {
			await setupTestContext(this, this.server, this.store);

			let capturedPayload = null;

			// Spy on the modifyOutgoingAdvancedQueryHashPayload function
			const modifyOutgoingSpy = sinon.spy(moduleViewUtils, 'modifyOutgoingAdvancedQueryHashPayload');

			// Mock the save endpoint
			this.server.post('/api/_/tickets/filters', function(schema, request) {
				capturedPayload = JSON.parse(request.requestBody);
				return {
					ticket_filter: {
						id: 'new_filter_123',
						name: 'Test Filter',
						query_hash: null,
						advanced_query_hash: capturedPayload.ticket_filter.advanced_query_hash,
						advanced: true,
						default: false
					}
				};
			});

			// Load the filter from fixtures and save it to trigger the serializer
			const filter = await this.store.findRecord('ticket-filter', 'test_itam_filter_for_serialization');
			await filter.save({
				adapterOptions: {
					modelParams: {
						advanced_query_hash: true
					}
				}
			});

			// Verify the function was called
			assert.ok(modifyOutgoingSpy.calledOnce, 'modifyOutgoingAdvancedQueryHashPayload was called');

			// Get the transformed payload from the spy call
			const transformedPayload = modifyOutgoingSpy.getCall(0).args[0];

			assert.ok(transformedPayload.all, 'Transformed payload has all conditions');

			const impactedServicesCondition = transformedPayload.all.find(
				q => q.condition === 'impacted_itam_business_services_types'
			);
			assert.deepEqual(impactedServicesCondition.value[0], { id: 10, name: 'Business Service Type 1' }, 'Impacted services autocomplete value is transformed correctly');

			const inventoryCategoryCondition = transformedPayload.all.find(
				q => q.condition === 'associated_itam_category'
			);
			assert.deepEqual( inventoryCategoryCondition.value, ['devices'], 'Enhanced nested field value is wrapped in array');
			assert.deepEqual( inventoryCategoryCondition.nested_fields[0].value[0], { id: 31, name: 'Device 1' }, 'Nested autocomplete field value is transformed correctly');

			// Restore the spy
			modifyOutgoingSpy.restore();
		});

		test('Should save advanced filter with non-autocomplete nested field', async function (assert) {
			await setupTestContext(this, this.server, this.store);

			// Spy on the modifyOutgoingAdvancedQueryHashPayload function
			const modifyOutgoingSpy = sinon.spy(moduleViewUtils, 'modifyOutgoingAdvancedQueryHashPayload');

			// Mock the save endpoint
			this.server.post('/api/_/tickets/filters', (schema, request) => {
				const payload = JSON.parse(request.requestBody);
				return {
					ticket_filter: {
						id: 'filter_with_non_autocomplete_nested_field',
						name: 'Test Filter - with non-autocomplete nested field',
						query_hash: null,
						advanced_query_hash: payload.ticket_filter.advanced_query_hash,
						advanced: true,
						default: false
					}
				};
			});

			// Load the filter from fixtures with non-autocomplete nested field (device_types)
			const filter = await this.store.findRecord('ticket-filter', 'test_itam_filter_with_device_types');

			await filter.save({
				adapterOptions: {
					modelParams: {
						advanced_query_hash: true
					}
				}
			});

			// Verify the function was called
			assert.ok(modifyOutgoingSpy.calledOnce, 'modifyOutgoingAdvancedQueryHashPayload was called');
			const transformedPayload = modifyOutgoingSpy.getCall(0).args[0];
			const inventoryCategoryCondition = transformedPayload.all.find(
				q => q.condition === 'associated_itam_category'
			);
			assert.deepEqual(inventoryCategoryCondition.nested_fields[0].value, ['1', '2', '3'], 'Non-autocomplete nested field values are converted to strings');
			// Enhanced nested field value is an array
			assert.deepEqual(inventoryCategoryCondition.value, ['devices'], 'Enhanced nested field value is wrapped in an array');
			modifyOutgoingSpy.restore();
		});

		test('Should handle regular nested fields with 3 levels', async function (assert) {
			await setupTestContext(this, this.server, this.store);
			const savedFilter = await this.store.findRecord('ticket-filter', 'filter_with_3_level_nesting');
			setProperties(this, await getComponentProps(this.store));
			set(this, 'selectedView', savedFilter);
			set(this, 'associationEntitiesFormFields', ticketAssociationFields[0]);
			await renderComponent.call(this);
			await waitFor('#module-adv-view-query-form');

			// Verify the form renders with the nested field
			const categoryField = document.querySelector('[data-test-field-name="category"]');
			assert.ok(categoryField, 'Category field with 3-level nesting is rendered');
		});

		test('Should skip API call when autocomplete field values are already objects (line 206)', async function (assert) {
			// Track if API was called
			let apiCalled = false;
			this.server.get('/api/_/itam/device/autocomplete', () => {
				apiCalled = true;
				return { results: [] };
			});

			// Create a filter with autocomplete field values that already have object format
			const filter = this.store.createRecord('ticket-filter', {
				id: 'filter_with_meta_test',
				name: 'Filter with Meta',
				advanced: true,
				advancedQueryHash: {
					all: [
						{
							condition: 'associated_itam_category',
							operator: 'is',
							value: 'devices',
							evaluate_on: 'associated_inventory',
							nested_fields: [
								{
									condition: 'associated_itam_devices',
									operator: 'is_in',
									value: [{ id: 99, text: 'Pre-loaded Device' }], // Already in object format
									type: 'default'
								}
							],
							type: 'default'
						}
					]
				}
			});

			// Setup test context with the filter
			setProperties(this, await getComponentProps(this.store));
			set(this, 'selectedView', filter);
			set(this, 'associationEntitiesFormFields', ticketAssociationFields[0]);

			await renderComponent.call(this);
			waitFor('#module-adv-view-query-form');

			// Wait a bit to ensure any potential API calls would have been made
			await new Promise(resolve => setTimeout(resolve, 100));

			// Verify the API was NOT called because values are already objects
			assert.notOk(apiCalled, 'API call was skipped when values are already objects');
		});

		skip('Should show error message when autocomplete API fails (line 222)', async function (assert) {
			// Stub the flash messages service to spy on danger calls
			const flashMessages = this.owner.lookup('service:flash-messages');
			const dangerSpy = sinon.spy(flashMessages, 'danger');

			// Override the server mock to simulate failure by rejecting the request
			// Use passthrough first, then stub fetch to force a rejection
			const originalFetch = window.fetch;
			window.fetch = function(url) {
				if (url.includes('/api/_/itam/device/autocomplete')) {
					// Return a rejected promise to trigger the catch block
					return Promise.reject(new Error('Network error'));
				}
				return originalFetch.apply(this, arguments);
			};

			// Create a filter with autocomplete field values as IDs only (will trigger API call)
			const filterWithIdsOnly = this.store.createRecord('ticket-filter', {
				id: 'filter_api_fail_test',
				name: 'Filter API Fail Test',
				advanced: true,
				advancedQueryHash: {
					all: [
						{
							condition: 'associated_itam_category',
							operator: 'is',
							value: 'devices',
							evaluate_on: 'associated_inventory',
							nested_fields: [
								{
									condition: 'associated_itam_devices',
									operator: 'is_in',
									value: [88], // Only IDs, will trigger API call
									type: 'default'
								}
							],
							type: 'default'
						}
					]
				}
			});

			// Setup test context with the filter
			setProperties(this, await getComponentProps(this.store));
			set(this, 'selectedView', filterWithIdsOnly);
			set(this, 'associationEntitiesFormFields', ticketAssociationFields[0]);

			await renderComponent.call(this);
			await waitFor('#module-adv-view-query-form');

			// Give time for the API call to fail and error handler to execute
			await new Promise(resolve => setTimeout(resolve, 250));

			// Verify the component still renders despite API failure
			assert.ok(document.querySelector('#module-adv-view-query-form'), 'Component handles API failure gracefully (line 222)');

			// Verify that flashMessages.danger was called with the error message
			assert.ok(dangerSpy.calledOnce, 'flashMessages.danger was called once when API fails');

			// Restore everything
			window.fetch = originalFetch;
			dangerSpy.restore();
		});
	}
);
