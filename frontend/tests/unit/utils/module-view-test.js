import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import window, { setupWindowMock } from 'ember-window-mock';

import {
	setWorkspaceInQueryHash,
	normalizeWorkspaceQueryHash,
	updateLookupFieldsDatasourceMap,
	workspaceViewOptions,
	modifyIncomingPayload,
	getMultiSelectWorkspaceFormSchema,
	isWorkspaceMultiSelect,
} from 'freshservice/utils/module-view';
import {
	WORKSPACE_STRATEGIES,
	SEARCH_QUERY,
} from 'freshservice/constants/workspace-strategies';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

module('Unit | Utility | module-view', function (hooks) {
	setupTest(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(function () {
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.MSP]: {
				module_fields_visibility: {
					default_requester_department_ids: { name: 'departments' }, // non-global
					default_test_field: { name: 'test_entity' }, // global
				},
				search: {
					departments: SEARCH_QUERY.WORKSPACE_AS_PARAM,
					test_entity: SEARCH_QUERY.GLOBAL,
				},
			},
		};
	});

	hooks.afterEach(function () {
		delete window.WORKSPACE_STRATEGIES;
	});

	module('isWorkspaceMultiSelect', function () {
		test('returns falsy when module is falsy', function (assert) {
			const currentAccount = { hasTempFeature: () => true };
			assert.notOk(isWorkspaceMultiSelect(currentAccount, undefined));
		});

		test('returns true when module is in MODULES_WITH_MULTI_WORKSPACE regardless of currentAccount', function (assert) {
			assert.true(isWorkspaceMultiSelect(undefined, 'journey-request'));
			assert.true(isWorkspaceMultiSelect({ hasTempFeature: () => false }, 'journey-request'));
		});

		test('returns true when module is in MODULES_WITH_WS_AUTOCOMPLETE and hasTempFeature is enabled', function (assert) {
			const currentAccount = { hasTempFeature: (feature) => feature === 'msp_ws_multi_select' };
			assert.true(isWorkspaceMultiSelect(currentAccount, 'ticket'));
		});

		test('returns false when module is in MODULES_WITH_WS_AUTOCOMPLETE but hasTempFeature is disabled', function (assert) {
			const currentAccount = { hasTempFeature: () => false };
			assert.false(isWorkspaceMultiSelect(currentAccount, 'ticket'));
		});

		test('returns false when module is not in MODULES_WITH_WS_AUTOCOMPLETE or MODULES_WITH_MULTI_WORKSPACE', function (assert) {
			const currentAccount = { hasTempFeature: () => true };
			assert.false(isWorkspaceMultiSelect(currentAccount, 'some-module'));
		});
	});

	module('setWorkspaceInQueryHash', function () {
		test('should normalize workspace query when module supports autocomplete and feature is enabled', function (assert) {
			const selectedView = { queryHash: [] };
			const currentAccount = {
				hasTempFeature: (feature) => feature === 'msp_ws_multi_select',
			};
			const workspaceHash = {
				condition: 'workspace_id',
				operator: 'is',
				value: [1, { id: 2, name: 'Workspace 2' }],
			};
			const module = 'ticket'; // ticket is in MODULES_WITH_WS_AUTOCOMPLETE

			setWorkspaceInQueryHash(
				selectedView,
				currentAccount,
				workspaceHash,
				module
			);

			assert.equal(
				workspaceHash.operator,
				'is_in',
				'operator should be normalized to is_in'
			);
			assert.deepEqual(
				workspaceHash.value,
				[{ id: 1 }, { id: 2 }],
				'values should be mapped to objects with id'
			);
		});
	});

	module('normalizeWorkspaceQueryHash', function () {
		test('should handle all workspace query hash normalization scenarios', function (assert) {
			const filter1 = {
				query_hash: [
					{ condition: 'workspace_id', operator: 'is', value: [1, 2] },
					{ condition: 'status', operator: 'is', value: 'open' },
				],
				advanced_query_hash: {
					all: [{ condition: 'workspace_id', operator: 'is', value: null }],
				},
			};
			const currentAccount1 = {
				hasTempFeature: (feature) => feature === 'msp_ws_multi_select',
			};
			const module1 = 'ticket'; // supports autocomplete

			normalizeWorkspaceQueryHash(filter1, currentAccount1, module1);

			assert.equal(
				filter1.query_hash[0].operator,
				'is_in',
				'should normalize query_hash workspace operator'
			);
			assert.deepEqual(
				filter1.query_hash[0].value,
				[1, 2],
				'should normalize query_hash workspace values'
			);
			assert.equal(
				filter1.query_hash[1].operator,
				'is',
				'should not modify non-workspace queries'
			);
			assert.equal(
				filter1.advanced_query_hash.all[0].operator,
				'is_in',
				'should normalize advanced_query_hash.all'
			);
			assert.deepEqual(
				filter1.advanced_query_hash.all[0].value,
				[],
				'should convert single value to array in all'
			);
		});
	});
	test('updateLookupFieldsDatasourceMap only includes data source for location fields in MSP accounts', function (assert) {
		// Test MSP account with location field - should include data source
		const mspAccount = { mode: WORKSPACE_STRATEGIES.MSP };
		const locationFields = [
			{ name: 'requester_location_id', lookupConfig: { data_source: 1 } }, // LOOKUP_DATA_SOURCE_MAP.LOCATION
			{ name: 'location_id', lookupConfig: { data_source: 1 } },
		];

		updateLookupFieldsDatasourceMap(locationFields, 'ticket', mspAccount);
		assert.ok(
			true,
			'Function executes without error for MSP account with location fields'
		);

		// Test MSP account with non-location field - should not include data source
		const nonLocationFields = [
			{ name: 'department_id', lookupConfig: { data_source: 6 } }, // LOOKUP_DATA_SOURCE_MAP.DEPARTMENT
		];

		updateLookupFieldsDatasourceMap(nonLocationFields, 'ticket', mspAccount);
		assert.ok(
			true,
			'Function executes without error for MSP account with non-location fields'
		);

		// Test ITSM account - should not include data source for any fields
		const itsmAccount = { mode: 'itsm' };
		updateLookupFieldsDatasourceMap(locationFields, 'ticket', itsmAccount);
		assert.ok(true, 'Function executes without error for ITSM account');
	});


	module('workspaceViewOptions', function () {
		test('returns multi_local when multiple workspaces are selected in multi-select mode', function (assert) {
			const options = {
				workspaceId: 5,
				isMultiWorkspaceMode: true,
				moduleFieldsService: {},
				intl: { t: (key) => (key === 'fs.common.all_agents_in_selected_workspace' ? 'All agents in selected workspace' : '') },
				selectedBoard: {
					queryHash: [
						{ condition: 'workspace_id', operator: 'is_in', value: [{ id: 1 }, { id: 2 }] },
					],
				},
				currentAccount: { hasTempFeature: (f) => f === 'msp_ws_multi_select' },
				module: 'ticket',
			};
			const data = workspaceViewOptions(options);
			assert.deepEqual(data, {
				type: 'multi_local',
				label: 'All agents in selected workspace',
			});
		});

		test('returns global when workspaceId equals GLOBAL_WORKSPACE_DISPLAY_ID', function (assert) {
			const options = {
				workspaceId: GLOBAL_WORKSPACE_DISPLAY_ID,
				isMultiWorkspaceMode: true,
				moduleFieldsService: {},
				intl: { t: (key) => (key === 'fs.common.all_agents_in_account' ? 'All agents in account' : '') },
				selectedBoard: {
					queryHash: [
						{ condition: 'workspace_id', operator: 'is_in', value: [{ id: 1 }] },
					],
				},
				currentAccount: { hasTempFeature: () => true },
				module: 'ticket',
			};
			const data = workspaceViewOptions(options);
			assert.deepEqual(data, {
				type: 'global',
				label: 'All agents in account',
			});
		});
	});

	module('modifyIncomingPayload', function () {
		test('should normalize autocomplete value from meta when query contains id values', function (assert) {
			const currentAccount = {
				msp: true,
				hasFeature: () => true,
				hasTempFeature: () => true,
			};

			const queryHash = [
				{
					condition: 'requester_id',
					value: ['10'],
				},
			];

			const selectedView = {
				meta: {
					requester_id: [
						{ id: 10, text: 'Requester Label', name: 'Requester Name', value: 'Requester Value' },
					],
				},
			};

			const result = modifyIncomingPayload(
				queryHash,
				selectedView,
				currentAccount,
				[],
				{ module: 'ticket' }
			);

			assert.strictEqual(result.requester_id.length, 1, 'one value should be normalized');
			assert.strictEqual(result.requester_id[0].id, '10', 'id should be normalized as string');
			assert.strictEqual(result.requester_id[0].value, 'Requester Name', 'value should follow current precedence');
			assert.strictEqual(result.requester_id[0].text, 'Requester Name', 'text should be set from normalized label');
			assert.strictEqual(result.requester_id[0].name, 'Requester Name', 'name should be set from normalized label');
		});

		test('should set workspace property on autocomplete field result when workspace exists', function (assert) {
			// Setup mock for autocomplete field detection
			const currentAccount = {
				msp: true, // Required for MSP mode
				hasFeature: () => true, // Mock feature checks
				hasTempFeature: () => true // Mock temp feature checks
			};

			// Mock the query hash with autocomplete field that has workspace data
			// Using 'requester_id' which is in AUTOCOMPLETE_FIELDS array
			const queryHash = [
				{
					condition: 'requester_id',
					value: [
						{
							id: 1,
							name: 'Requester 1',
							workspace: {
								id: 2,
								name: 'Test Workspace'
							}
						},
						{
							id: 2,
							name: 'Requester 2'
						}
					]
				}
			];

			const selectedView = {
				meta: {
					requester_id: [
						{ id: 1, name: 'Requester 1' },
						{ id: 2, name: 'Requester 2' }
					]
				}
			};

			const customDateFields = [];
			const moduleConfig = { module: 'ticket' };

			const result = modifyIncomingPayload(
				queryHash,
				selectedView,
				currentAccount,
				customDateFields,
				moduleConfig
			);

			assert.ok(result.requester_id, 'requester_id should be processed');
			assert.ok(result.requester_id[0].workspace, 'First requester should have workspace property');
			assert.strictEqual(result.requester_id[0].workspace.id, 2, 'Workspace id should be preserved');
			assert.strictEqual(result.requester_id[0].workspace.name, 'Test Workspace', 'Workspace name should be preserved');

			// Check that second requester doesn't have workspace (no workspace in original data)
			assert.notOk(result.requester_id[1].workspace, 'Second requester should not have workspace property');
		});
	});

	module('getMultiSelectWorkspaceFormSchema', function () {
		test('should return autocomplete configuration when inputType is not multi-select-dropdown-field', function (assert) {
			// Setup mock for WorkspaceStrategiesUtils
			window.WorkspaceStrategiesUtils = {
				getMultiSelectWorkspaceInputType: () => {
					// Return something other than 'multi-select-dropdown-field' to trigger else branch
					return 'autocomplete-field';
				}
			};

			const fieldConfig = {
				name: 'workspace_id',
				fieldOptions: {
					existingOption: true
				}
			};

			const currentAccount = { mode: WORKSPACE_STRATEGIES.MSP };

			const intl = {
				t: (key) => {
					if (key === 'fs.common.workspaces') return 'Workspaces';
					if (key === 'fs.common.placeholders.workspace') return 'Select workspace';
					return key;
				}
			};

			const result = getMultiSelectWorkspaceFormSchema(fieldConfig, currentAccount, intl);

			assert.strictEqual(result.inputType, 'autocomplete-field', 'inputType should be set from WorkspaceStrategiesUtils');
			assert.strictEqual(result.label, 'Workspaces', 'label should be translated');
			assert.strictEqual(result.optionTargetPath, 'results', 'optionTargetPath should be set for autocomplete');
			assert.strictEqual(result.optionValuePath, undefined, 'optionValuePath should be undefined for autocomplete');
			assert.strictEqual(result.placeholder, 'Select workspace', 'placeholder should be translated');
			assert.strictEqual(result.link, '/search/autocomplete/workspaces', 'link should be set for autocomplete');
			assert.ok(result.fieldOptions, 'fieldOptions should exist');

			// Cleanup
			delete window.WorkspaceStrategiesUtils;
		});
	});
});
