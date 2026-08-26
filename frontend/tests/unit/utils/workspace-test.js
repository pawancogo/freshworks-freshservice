import { module, test } from 'qunit';
import {
	isITWorkspaceType,
	sortWorkspaces,
	filterObjectsByKey,
	filterRulesByFields,
	getAutocompleteSearchUrl,
	excludeBusinessAgents,
	getPrivilegedWsId,
	groupOptionsByWorkspace,
	workspaceUrlPrefix,
	isInvalidWsPath,
	handleNonWorkspaceRouteChange,
	appendAutoCompleteQueryParams,
	resetFieldValuesByWorkspace,
	updateUrlsWithWorkspaceIds,
	shouldShowWorkspaceForField,
	shouldIncludeDataSourceForField,
	formatOptionsWithWorkspace,
	getWorkspaceIdFromPath
} from 'freshservice/utils/workspace';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { WORKSPACE_STRATEGIES, SEARCH_QUERY } from 'freshservice/constants/workspace-strategies';

import { TEMPLATE_TYPES } from 'freshservice/constants/workspace/common';
import {MOCK_ACCOUNT_DATA} from "freshservice/tests/data/mock-current-account";
import window, { setupWindowMock } from 'ember-window-mock';
import { setupTest } from 'ember-qunit';
import ENV from 'freshservice/config/environment';
import sinon from 'sinon';

const MOCK_WORKSPACE = {
  templateType: TEMPLATE_TYPES.hr
}

const BUSINESS_RULES = [ {"id":0,"name":"Test BR1","condition_data":{},"action_data":{"action":[{"name":["group_id","priority"],"values":[3,4,5],"property":""}]}},
								{"id":2,"name":"Test BR2","condition_data":{},"action_data":{"action":[{"name":["source","type"],"values":[3,4,5],"property":""}]}},
								{"id":4,"name":"Test BR3","condition_data":{},"action_data":{"action":[{"name":["responder_id","severity"],"property":""}]}},
								{"id":9,"name":"Test BR4","condition_data":{},"action_data":{"action":[{"name":["impact","urgency"],"property":""}]}}
							];

const FILTER_SOURCE_ARRAY = [ { id: '1', agentName: 'agent1' }, { id: '2', agentName: 'agent2'}, { id: '3', agentName: 'agent3'} ];

const getAutocompleteUrlOptions = (mode, workspaceId) => {
	return {
		path: 'tags',
		module: 'ticket',
		workspaceId,
		currentAccount: {
			mode
		}
	};
};

let MOCK_WORKSPACE_STRATEGIES_UTILS = {
    getsearchVisiblityStrategy: sinon.stub(),
    getWorkspacesOfField: sinon.stub(),
    getWorkspaceUrlConfig: sinon.stub(),
};

const BASE_PATH = 'search/autocomplete/requesters';

const WORKSPACE_ID = 123;

const EXPECTED_QUERY_PARAMS = 'include_workspaces=true&belongs_to_workspace_id=123';

module('Unit | Utility | workspace', function (hooks) {
	setupTest(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(function () {
		window.WorkspaceStrategiesUtils = MOCK_WORKSPACE_STRATEGIES_UTILS;

		// Mock WORKSPACE_STRATEGIES for testing
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.MSP]: {
				search: {
					requesters: SEARCH_QUERY.BELONGS_TO,
					requester_groups: SEARCH_QUERY.WORKSPACE_AS_PARAM,
					locations: SEARCH_QUERY.WORKSPACE_AS_PARAM,
					departments: SEARCH_QUERY.WORKSPACE_AS_PARAM,
					agents: SEARCH_QUERY.BELONGS_TO,
					users: SEARCH_QUERY.BELONGS_TO,
				},
				module_fields_visibility: {
					default_requester_location_id: {
						visibility: 1, // LOCAL
						data_source: 1, // LOCATION
						name: 'locations'
					},
					default_requester_department_ids: {
						visibility: 1, // LOCAL
						data_source: 6, // DEPARTMENT
						name: 'departments'
					},
					default_requester_id: {
						visibility: 1, // LOCAL
						data_source: 2, // REQUESTER
						name: 'requesters'
					},
					default_agent: {
						visibility: 3, // BELONGS_TO_WORKSPACE
						data_source: 3, // AGENT
						name: 'agents'
					},
					default_user: {
						visibility: 3, // BELONGS_TO_WORKSPACE
						data_source: 5, // USER
						name: 'users'
					}
				}
			},
			[WORKSPACE_STRATEGIES.ITSM]: {
				search: {
					requesters: SEARCH_QUERY.GLOBAL,
					requester_groups: SEARCH_QUERY.GLOBAL,
					locations: SEARCH_QUERY.GLOBAL,
					departments: SEARCH_QUERY.GLOBAL,
					agents: SEARCH_QUERY.GLOBAL,
					users: SEARCH_QUERY.GLOBAL,
				},
				module_fields_visibility: {
					default_requester_location_id: {
						visibility: 0, // GLOBAL
						data_source: 1, // LOCATION
						name: 'locations'
					},
					default_requester_department_ids: {
						visibility: 0, // GLOBAL
						data_source: 6, // DEPARTMENT
						name: 'departments'
					},
					default_requester_id: {
						visibility: 0, // GLOBAL
						data_source: 2, // REQUESTER
						name: 'requesters'
					}
				}
			}
		};
	  });

	  hooks.afterEach(function () {
		delete window.WorkspaceStrategiesUtils;
		delete window.WORKSPACE_STRATEGIES;
	  });

	test('isITWorkspaceType util function', function (assert) {
		assert.false(isITWorkspaceType(), 'returns false if workspace is not passed as an argument');

		assert.false(isITWorkspaceType(MOCK_WORKSPACE), 'returns false when workspace is other than IT type');

		MOCK_WORKSPACE.templateType = TEMPLATE_TYPES.it;
		assert.true(isITWorkspaceType(MOCK_WORKSPACE), 'returns true when workspace is IT type');

		MOCK_WORKSPACE.templateType = TEMPLATE_TYPES.blank_template;
    MOCK_WORKSPACE.preferences = {
      business_function: TEMPLATE_TYPES.it
    }
    assert.true(isITWorkspaceType(MOCK_WORKSPACE), 'returns true when template type is blank but business function is IT');
	});

	test('sort the workspaces, if account has workspace reorder ids', function(assert) {
		const workspaces = [...MOCK_ACCOUNT_DATA.workspaces];
		sortWorkspaces(workspaces, [3,2,1]);
		assert.equal(workspaces[0].id, 3, 'Workspace[0] is 3');
	});

	test('do not sort the workspaces, if account has no workspace reorder ids ', function(assert) {
		const workspaces = [...MOCK_ACCOUNT_DATA.workspaces];
		sortWorkspaces(workspaces, []);
		assert.equal(workspaces[0].id, 2, 'Workspace[0] is 2');
	});

	test('do not sort the workspaces, if the workspaces are empty', function(assert) {
		const workspaces = [];
		sortWorkspaces(workspaces, [3,2,1]);
		assert.equal(workspaces.length, 0, 'Workspace is empty');
	});

	test('filterRulesByFields() should return an empty array when businessRules is not an array or is an empty array', function(assert) {
		let result = filterRulesByFields(null, ['field1']);
		assert.deepEqual(result, [], 'Returns an empty array when businessRules is null');

		result = filterRulesByFields([], ['field1']);
		assert.deepEqual(result, [], 'Returns an empty array when businessRules is an empty array');
	});

	test('filterRulesByFields() should return an empty array when no action fields match', function(assert) {
		const fields = ['department'];
		const result = filterRulesByFields(BUSINESS_RULES, fields);
		assert.deepEqual(result, [], 'Returns an empty array when no action fields match');
	});

	  test('filterRulesByFields() should return matching rules when action fields match', function(assert) {
		const fields = ['group_id','responder_id'];
		const result = filterRulesByFields(BUSINESS_RULES, fields);
		assert.equal(result.length, 2, 'Returns one matching rule');
		assert.deepEqual(result, [BUSINESS_RULES[0],BUSINESS_RULES[2]], 'Returns the correct matching rule');
	});

	  test('filterRulesByFields() should work when fields is an empty array', function(assert) {
		const businessRules = [ {"id":0,"name":"Test BR1","condition_data":{},"action_data":{"action":[{"name":["group_id","priority"],"values":[3,4,5],"property":""}]}},
								{"id":2,"name":"Test BR2","condition_data":{},"action_data":{"action":[{"name":["source","type"],"values":[3,4,5],"property":""}]}}
							]
		const result = filterRulesByFields(businessRules, []);
		assert.deepEqual(result, [], 'Returns an empty array when fields is empty');
	});

	test('filterObjectsByKey() should return an empty array when sourceArray is not an array or is empty', function(assert) {
		let result = filterObjectsByKey(null, ['1']);
		assert.deepEqual(result, [], 'Returns an empty array when sourceArray is null');

		result = filterObjectsByKey([], ['1']);
		assert.deepEqual(result, [], 'Returns an empty array when sourceArray is empty');
	});

	test('filterObjectsByKey() should return an empty array when keyToFilterBy does not exist in objects', function(assert) {
		const sourceArray = [ { agentName: 'agent1', idVal: '0' }, { agentName: 'agent2', idVal: '1' } ];
		const result = filterObjectsByKey(sourceArray, ['1'], 'id');
		assert.deepEqual(result, [], 'Returns an empty array when keyToFilterBy does not exist');
	});

	test('filterObjectsByKey() should return an empty array when no objects match the filter values', function(assert) {
		const sourceArray = [ { id: '0', agentName: 'agent1' }, { id: '1', agentName: 'agent2'} ];
		const filterValues = [3];
		const result = filterObjectsByKey(sourceArray, filterValues, 'id');
		assert.deepEqual(result, [], 'Returns an empty array when no objects match the filter values');
	});

	test('filterObjectsByKey() should return matching objects', function(assert) {
		const filterValues = [1, 3];
		const result = filterObjectsByKey(FILTER_SOURCE_ARRAY, filterValues);
		assert.equal(result.length, 2, 'Returns two matching objects');
		assert.deepEqual(result, [FILTER_SOURCE_ARRAY[0], FILTER_SOURCE_ARRAY[2]], 'Returns matching objects');
	});

	test('filterObjectsByKey() should handle undefined and null keys properly', function(assert) {
		const sourceArray = [ { id: '1', agentName: 'agent1' }, { agentName: 'agent2'}, { id: null, agentName: 'agent3'} ];
		const filterValues = [1, 2];
		const result = filterObjectsByKey(sourceArray, filterValues);
		assert.equal(result.length, 1, 'Filters out objects without valid id');
		assert.deepEqual(result[0], sourceArray[0], 'Only the object with matching id is returned');
	});

	test('filterObjectsByKey() should work with custom keyToFilterBy', function(assert) {
		const filterValues = ['agent1', 'agent3'];
		const result = filterObjectsByKey(FILTER_SOURCE_ARRAY, filterValues, 'agentName');
		assert.equal(result.length, 2, 'Returns one matching object');
		assert.deepEqual(result, [FILTER_SOURCE_ARRAY[0], FILTER_SOURCE_ARRAY[2]], 'Returns the correct object for custom keyToFilterBy');
	});

	test('filterObjectsBykey() should return [] nothing is passed', function(assert) {
		assert.expect(1);
		const result = filterObjectsByKey();
		assert.deepEqual(result, [], 'Returns an empty array');
	});

	test('filterRulesByFields() should return [] nothing is passed', function(assert) {
		assert.expect(1);
		const result = filterRulesByFields();
		assert.deepEqual(result, [], 'Returns an empty array');
	});

	test('returns correct URL when setHost is true and environment is development', function (assert) {
		assert.expect(1);
		let sandbox = sinon.createSandbox();
		sandbox.stub(ENV, 'environment').value('development');
		sandbox.stub(ENV, 'APP').value({ hostURL: 'https://dev.example.com' });
		sandbox.stub(ENV, 'workspacePath').value('/ws/');
		MOCK_WORKSPACE_STRATEGIES_UTILS.getsearchVisiblityStrategy.returns(0);

		let url = getAutocompleteSearchUrl({ path: 'test', setHost: true, workspaceId: 123, module: 'ticket' });

		assert.equal(
			url,
			'https://dev.example.com/ws/123/search/autocomplete/test?taggable_type=Helpdesk::Ticket',
			'URL includes hostURL, workspaceId, and taggable_type in development'
		);

		sandbox.restore();
	});

	test('returns correct URL when setHost is false (no host URL included)', function (assert) {
		assert.expect(1);
		let sandbox = sinon.createSandbox();
		sandbox.stub(ENV, 'environment').value('development');
		sandbox.stub(ENV, 'workspacePath').value('/ws/');

		let url = getAutocompleteSearchUrl({ path: 'test', setHost: false, workspaceId: 123, module: 'ticket' });

		assert.equal(
			url,
			'/ws/123/search/autocomplete/test?taggable_type=Helpdesk::Ticket',
			'URL does not include hostURL when setHost is false'
		);

		sandbox.restore();
	});

	test('returns correct URL when environment is not development', function (assert) {
		assert.expect(1);
		let sandbox = sinon.createSandbox();
		sandbox.stub(ENV, 'environment').value('production');
		sandbox.stub(ENV, 'workspacePath').value('/ws/');

		let url = getAutocompleteSearchUrl({ path: 'test', setHost: true, workspaceId: 123, module: 'ticket' });

		assert.equal(
			url,
			'/ws/123/search/autocomplete/test?taggable_type=Helpdesk::Ticket',
			'URL does not include hostURL in production'
		);

		sandbox.restore();
	});

	test('returns correct URL when workspaceId is not provided', function (assert) {
		assert.expect(1);
		let sandbox = sinon.createSandbox();
		sandbox.stub(ENV, 'environment').value('development');
		sandbox.stub(ENV, 'APP').value({ hostURL: 'https://dev.example.com' });

		let url = getAutocompleteSearchUrl({ path: 'test', setHost: true, workspaceId: null, module: 'change' });

		assert.equal(
			url,
			'https://dev.example.com/search/autocomplete/test?taggable_type=Itil::Change',
			'URL does not include workspacePath when workspaceId is null'
		);

		sandbox.restore();
	});


	test('getAutocompleteSearchUrl() should return the autocomplete URL based on the passed module and add workspace as its passed', function(assert) {
		const TAGS_AUTOCOMPLETE_URL = '/ws/2/search/autocomplete/tags?taggable_type=Helpdesk::Ticket';
		const options = getAutocompleteUrlOptions('itsm', 2);
		const result = getAutocompleteSearchUrl(options);
		assert.equal(result, TAGS_AUTOCOMPLETE_URL, '"/ws/2/search/autocomplete/tags?taggable_type=Helpdesk::Ticket" is returned for mode "ITSM" if workspaceId is passed');
	});

	test('getAutocompleteSearchUrl() should return the autocomplete URL based on the passed module and does not include workspace id if not passed', function(assert) {
		const TAGS_AUTOCOMPLETE_URL = '/search/autocomplete/tags?taggable_type=Helpdesk::Ticket';
		const options = getAutocompleteUrlOptions('itsm');
		const result = getAutocompleteSearchUrl(options);
		assert.equal(result, TAGS_AUTOCOMPLETE_URL, '"/search/autocomplete/tags?taggable_type=Helpdesk::Ticket" is returned for mode "ITSM" if workspaceId is not passed');
	});

	test('excludeBusinessAgents test', function(assert) {
		assert.expect(1);
		const agents = [
			{
				id: 1,
				name: 'Agent 1',
				businessAgent: true
			},
			{
				id: 2,
				name: 'Agent 2',
				businessAgent: true
			},
			{
				id: 3,
				name: 'Agent 3',
				businessAgent: false
			}
		];
		const result = excludeBusinessAgents(agents);
		assert.strictEqual(result.length, 1, 'should return only non-business agents');
	})

	module('MSP mode', function (hooks) {
		hooks.afterEach(async function () {
			delete window.WorkspaceStrategiesUtils;
		});

		test('getAutocompleteSearchUrl() should return the autocomplete URL based on the passed module for msp mode', function(assert) {
			const TAGS_AUTOCOMPLETE_URL = '/ws/1/search/autocomplete/tags?taggable_type=Helpdesk::Ticket';
			const options = getAutocompleteUrlOptions('msp', 2);

			window.WorkspaceStrategiesUtils = {
				getClientIdFromStrategy: function () {
					return 1;
				},
				getsearchVisiblityStrategy: function () {
					return 0;
				},
			}

			const result = getAutocompleteSearchUrl(options);
			assert.equal(result, TAGS_AUTOCOMPLETE_URL, '"/ws/1/search/autocomplete/tags?taggable_type=Helpdesk::Ticket" though current workspace id is 2, URL autosuggest should have global workspace id');
		});


		test('should return URL with include_workspaces and belongs_to_workspace_id', function(assert) {
			const REQUESTERS_AUTOCOMPLETE_URL = '/search/autocomplete/requesters?all_users=true&include_workspaces=true&belongs_to_workspace_id=2';
			const options = {
				path: 'search/autocomplete/requesters?all_users=true',
				workspaceId: 2,
				currentAccount: { 'msp': true },
			};
			MOCK_WORKSPACE_STRATEGIES_UTILS.getsearchVisiblityStrategy.returns(3);
			const result = getAutocompleteSearchUrl(options);
			assert.equal(result, REQUESTERS_AUTOCOMPLETE_URL, '"/search/autocomplete/requesters?all_users=true&include_workspaces=true&belongs_to_workspace_id=2" for msp mode');
		});

		test('should return URL with workspaceId as param', function(assert) {
			const DEPARTMENTS_AUTOCOMPLETE_URL = '/search/autocomplete/departments?workspace_id=2';
			const options = {
				path: 'search/autocomplete/departments',
				workspaceId: 2,
				currentAccount: { 'msp': true },
			};
			MOCK_WORKSPACE_STRATEGIES_UTILS.getsearchVisiblityStrategy.returns(2);
			const result = getAutocompleteSearchUrl(options);
			assert.equal(result, DEPARTMENTS_AUTOCOMPLETE_URL, '"/search/autocomplete/departments?workspace_id=2" for msp mode');
		});

	});

	test('returns first privileged workspace (excluding GLOBAL_WORKSPACE_DISPLAY_ID) when workspaceId is GLOBAL_WORKSPACE_DISPLAY_ID', function(assert) {
    assert.expect(1);
		let result = getPrivilegedWsId(GLOBAL_WORKSPACE_DISPLAY_ID, ['3', '4']);
    assert.strictEqual(result, '3', 'Returns first privileged workspace that is not GLOBAL_WORKSPACE_DISPLAY_ID');
  });

  test('returns workspaceId if it exists in privilegedWorkspaces', function(assert) {
    assert.expect(1);
		let result = getPrivilegedWsId('5', ['1', '5', '6']);
    assert.strictEqual(result, '5', 'Returns the workspaceId if it is in privilegedWorkspaces');
  });

  test('returns PRIMARY_WORKSPACE_DISPLAY_ID if workspaceId is not in privilegedWorkspaces', function(assert) {
    assert.expect(1);
		let result = getPrivilegedWsId('7', ['1', '5', '6']);
    assert.strictEqual(result, PRIMARY_WORKSPACE_DISPLAY_ID, 'Returns PRIMARY_WORKSPACE_DISPLAY_ID if workspaceId is not privileged');
  });

  test('returns PRIMARY_WORKSPACE_DISPLAY_ID when privilegedWorkspaces is empty', function(assert) {
    assert.expect(1);
		let result = getPrivilegedWsId('7', []);
    assert.strictEqual(result, PRIMARY_WORKSPACE_DISPLAY_ID, 'Returns PRIMARY_WORKSPACE_DISPLAY_ID if no privileged workspaces are provided');
  });

	test('returns GLOBAL_WORKSPACE_DISPLAY_ID when includeGlobal is true and workspaceId is GLOBAL_WORKSPACE_DISPLAY_ID', function(assert) {
    assert.expect(1);
		let result = getPrivilegedWsId(GLOBAL_WORKSPACE_DISPLAY_ID, ['1', '3', '4'], true);
    assert.strictEqual(result, GLOBAL_WORKSPACE_DISPLAY_ID, 'Returns GLOBAL_WORKSPACE_DISPLAY_ID if includeGlobal is true and workspaceId is GLOBAL_WORKSPACE_DISPLAY_ID');
  });

	// groupOptionsByWorkspace tests
	test('it groups options by workspace correctly', function(assert) {
		assert.expect(5);
    const options = [
      {
        id: 1,
        name: 'Option 1',
        workspace: { id: 123, name: 'IT Workspace' }
      },
      {
        id: 2,
        name: 'Option 2',
        workspace: { id: 123, name: 'IT Workspace' }
      },
      {
        id: 3,
        name: 'Option 3',
        workspace: { id: GLOBAL_WORKSPACE_DISPLAY_ID, name: 'Global' }
      },
      {
        id: 4,
        name: 'Option 3',
        workspace: { id: 456, name: 'HR Workspace' }
      }
    ];

    const result = groupOptionsByWorkspace(options);
    assert.equal(result.length, 3, 'Returns correct number of groups');
    assert.deepEqual(
      result[0],
      { id: 3, name: 'Option 3' },
      'Global workspace options are first and correctly formatted'
    );
    assert.equal(result[1].groupName, 'IT Workspace', 'IT Workspace group has correct name');
    assert.equal(result[1].options.length, 2, 'IT Workspace has correct number of options');
    assert.deepEqual(
      result[1].workspace,
      options[0].workspace,
      'Workspace info is preserved'
    );
  });

  test('it handles empty options array', function(assert) {
		assert.expect(1);
    const result = groupOptionsByWorkspace([]);
    assert.deepEqual(result, [], 'Returns empty array for empty input');
  });

  test('it handles options without workspace', function(assert) {
		assert.expect(1);
    const options = [
      { id: 1, name: 'Option 1' },
      { id: 2, name: 'Option 2' }
    ];
    const result = groupOptionsByWorkspace(options);
    assert.deepEqual(result, [], 'Ignores options without workspace property');
	});

	test('workspaceUrlPrefix returns empty string in test environment', function(assert) {
    assert.expect(1);
		let sandbox = sinon.createSandbox();
    sandbox.stub(ENV, 'environment').value('test');
    assert.strictEqual(
      workspaceUrlPrefix(),
      '',
      'returns empty string in test environment'
    );
		sandbox.restore();
  });

	test('workspaceUrlPrefix returns primary workspace ID for migration path', function(assert) {
		assert.expect(1);
		let sandbox = sinon.createSandbox();
    sandbox.stub(ENV, 'environment').value('development');

		window.location.pathname = '/workspaces/migrate';

			assert.strictEqual(
				workspaceUrlPrefix(),
				`ws/${PRIMARY_WORKSPACE_DISPLAY_ID}`,
				'returns primary workspace ID for migration path'
			);
		sandbox.restore();
	});

  test('workspaceUrlPrefix returns correct prefix without a slash when withoutSlash=true', function(assert) {
    assert.expect(1);
		let sandbox = sinon.createSandbox();
		sandbox.stub(ENV, 'environment').value('development');
    sandbox.stub(ENV, 'rootURL').value('/a/');
    window.location.pathname = '/custom-prefix/a/';
    const result = workspaceUrlPrefix(true);
    assert.strictEqual(result, 'custom-prefix');
		sandbox.restore();

  });

  test('workspaceUrlPrefix returns correct prefix with a trailing slash when withoutSlash=false', function(assert) {
    assert.expect(1);
		let sandbox = sinon.createSandbox();
		sandbox.stub(ENV, 'environment').value('development');
    sandbox.stub(ENV, 'rootURL').value('/a/');
    window.location.pathname = '/custom-prefix/app/';
    ENV.rootURL = '/app/';
    const result = workspaceUrlPrefix(false);
    assert.strictEqual(result, 'custom-prefix/');
		sandbox.restore();
  });

  test('workspaceUrlPrefix returns empty string when no prefix exists', function(assert) {
    assert.expect(1);
		let sandbox = sinon.createSandbox();
    sandbox.stub(ENV, 'rootURL').value('/app/');
    window.location.pathname = '/app/';
    assert.strictEqual(workspaceUrlPrefix(), '');
		sandbox.restore();
  });

	test('isInvalidWsPath when workspace path is not present in pathname', function(assert) {
		assert.expect(1);
		let sandbox = sinon.createSandbox();
    sandbox.stub(ENV, 'workspacePath').value('hr');
		window.location.pathname = '/hr/1';
		assert.notOk(isInvalidWsPath({}), 'returns false when workspace path is not present in pathname');
		sandbox.restore();
	})


	test('handleNonWorkspaceRouteChange attaches event listener on router', function(assert) {
		assert.expect(1);
    let routerMock = { one: sinon.stub() };
    handleNonWorkspaceRouteChange(routerMock);
    assert.ok(routerMock.one.calledOnce, 'router.one was called');
  });

  test('handleNonWorkspaceRouteChange does nothing if transition.from is missing', function(assert) {
		assert.expect(1);
    let routerMock = { one: sinon.stub() };
    let transitionMock = {
      from: null, // Simulate missing from route
      to: { parent: { localName: 'non-workspace-module' } }
    };

    handleNonWorkspaceRouteChange(routerMock);
    let callback = routerMock.one.firstCall.args[1];
    callback(transitionMock);
    assert.ok(true, 'No error occurs when from is missing');
  });

  test('handleNonWorkspaceRouteChange does nothing if both routes are workspace-specific', function(assert) {
    assert.expect(1);
		let routerMock = { one: sinon.stub() };
    let transitionMock = {
      from: { parent: { localName: 'alert-rules' } },
      to: { parent: { localName: 'oncall-schedules' } }
    };

    handleNonWorkspaceRouteChange(routerMock);
    let callback = routerMock.one.firstCall.args[1];

    callback(transitionMock);

    assert.ok(true, 'No redirect occurs when both are workspace-specific');
  });

  test('should append query params when strategy is LOCAL and baseCondition is true', function (assert) {
	MOCK_WORKSPACE_STRATEGIES_UTILS.getsearchVisiblityStrategy.returns(3);

	const result = appendAutoCompleteQueryParams({
	  basePath: BASE_PATH,
	  workspaceId: WORKSPACE_ID,
	  currentAccount: { mode: 'msp' },
	});

	assert.strictEqual(
	  result,
	  `${BASE_PATH}?${EXPECTED_QUERY_PARAMS}`,
	  'Appends query params when strategy is LOCAL and baseCondition is true'
	);
  });

  test('should not append query params when strategy is LOCAL and baseCondition is false', function (assert) {
	MOCK_WORKSPACE_STRATEGIES_UTILS.getsearchVisiblityStrategy.returns(1);

	const result = appendAutoCompleteQueryParams({
	  basePath: BASE_PATH,
	  workspaceId: WORKSPACE_ID,
	  currentAccount: { mode: 'msp' },
	  baseCondition: false,
	});

	assert.strictEqual(
	  result,
	  BASE_PATH,
	  'Should not append query params when strategy is LOCAL and baseCondition is false'
	);
  });

  test('should not append query params when strategy is GLOBAL', function (assert) {
	MOCK_WORKSPACE_STRATEGIES_UTILS.getsearchVisiblityStrategy.returns(0);

	const result = appendAutoCompleteQueryParams({
	  basePath: BASE_PATH,
	  workspaceId: WORKSPACE_ID,
	  currentAccount: { mode: 'msp' },
	});

	assert.strictEqual(
		result,
		BASE_PATH,
		'Should not append query params when strategy is GLOBAL'
	  );
  });

	test('should render base path when strategy is GLOBAL', function (assert) {
		const BASE_PATH = '/search/autocomplete/departments';
		const options = {
			path: 'search/autocomplete/departments',
			workspaceId: 2,
		};
		MOCK_WORKSPACE_STRATEGIES_UTILS.getsearchVisiblityStrategy.returns(1);
		const result = getAutocompleteSearchUrl(options);
		assert.equal(result, BASE_PATH, 'Base path is returned when strategy is GLOBAL');
		});

		test('resetFieldValuesByWorkspace handles all scenarios correctly', function(assert) {
			assert.expect(9);
			const warnStub = sinon.stub(console, 'warn');

			// Test case 1: Basic filtering with workspace availability
			const mockWorkspaces1 = [{ id: 1 }, { id: 2 }];
			const mockModel1 = {};
			const mockFields1 = [
				{ fieldName: 'department_ids', name: 'department_ids', fieldType: 'default_department' },
				{ name: 'priority' }
			];
			const mockCurrentAccount1 = { mode: WORKSPACE_STRATEGIES.MSP };

			// Initialize model values
			mockModel1.department_ids = [
				{ id: 1, name: 'IT Dept', workspace: { id: 1 } },
				{ id: 2, name: 'HR Dept', workspace: { id: 3 } },
				{ id: 3, name: 'Finance Dept' }
			];
			mockModel1.priority = [{ id: 1, name: 'High' }];
			MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspacesOfField.returns([1, 2]);
			resetFieldValuesByWorkspace(mockWorkspaces1, mockModel1, mockFields1, mockCurrentAccount1);

			assert.deepEqual(mockModel1.department_ids, [
				{ id: 1, name: 'IT Dept', workspace: { id: 1 } },
				{ id: 3, name: 'Finance Dept' }
			], 'Filters out department from unavailable workspace');
			assert.deepEqual(mockModel1.priority, [{ id: 1, name: 'High' }], 'Keeps priority value as no workspace filtering needed');
			assert.notOk(mockModel1.workspace_id, 'workspace_id condition is skipped');

			// Test case 2: Empty workspaces with GLOBAL_WORKSPACE_DISPLAY_ID
			const mockModel2 = {};
			const mockFields2 = [{ name: 'status', fieldType: 'default_department' }];
			const mockCurrentAccount2 = { mode: WORKSPACE_STRATEGIES.ITSM };

			// Initialize model values
			mockModel2.status = [{ id: 1, name: 'Open' }];
			MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspacesOfField.returns([GLOBAL_WORKSPACE_DISPLAY_ID]);
			resetFieldValuesByWorkspace(null, mockModel2, mockFields2, mockCurrentAccount2);

			assert.ok(MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspacesOfField.calledWithMatch({
				strategy: WORKSPACE_STRATEGIES.ITSM,
				workspaceIds: [GLOBAL_WORKSPACE_DISPLAY_ID],
				fieldConfig: sinon.match.has('name', 'status')
			}), 'Called with GLOBAL_WORKSPACE_DISPLAY_ID when no workspaces provided');
			assert.deepEqual(mockModel2.status, [{ id: 1, name: 'Open' }], 'Keeps all values when using global workspace');

			// Test case 3: onFieldChange callback is called when provided
			const mockModel3 = {};
			const mockFields3 = [{ fieldName: 'requester_id', name: 'requester_id', fieldType: 'default_requester' }];
			const mockCurrentAccount3 = { mode: WORKSPACE_STRATEGIES.MSP };

			// Initialize model values
			mockModel3.requester_id = [
				{ id: 1, name: 'User 1', workspace: { id: 1 } },
				{ id: 2, name: 'User 2', workspace: { id: 3 } }
			];
			const onFieldChangeStub = sinon.stub();

			MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspacesOfField.returns([1, 2]);
			resetFieldValuesByWorkspace(mockWorkspaces1, mockModel3, mockFields3, mockCurrentAccount3, onFieldChangeStub);

			assert.ok(onFieldChangeStub.calledOnce, 'onFieldChange callback is called when provided');
			assert.ok(onFieldChangeStub.calledWith(mockModel3, 'requester_id', mockModel3.requester_id), 'onFieldChange is called with correct parameters');

			resetFieldValuesByWorkspace(mockWorkspaces1, null, mockFields1, mockCurrentAccount1);
			assert.ok(warnStub.calledWithMatch(/Failed to access property/), 'Logs failed to access property warning');

			resetFieldValuesByWorkspace(mockWorkspaces1, Object.freeze({ department_ids: [] }), mockFields1, mockCurrentAccount1);
			assert.ok(warnStub.calledWithMatch(/Failed to set property 'department_ids' on model/), 'Logs failure to set property warning');

			warnStub.restore();
		});

	test('updateUrlsWithWorkspaceIds handles multiple workspace IDs correctly', function(assert) {
		assert.expect(4);

		// Test case 1: Single workspace
		const workspaces1 = [{ id: 1 }];
		const lookupConfig1 = { link: '/api/search' };
		const currentAccount1 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: true,
			paramName: 'workspace_ids'
		});
		const result1 = updateUrlsWithWorkspaceIds(workspaces1, lookupConfig1, currentAccount1);
		assert.strictEqual(result1, '/api/search?workspace_ids=1', 'Handles single workspace correctly');

		// Test case 2: Two workspaces (the problematic case)
		const workspaces2 = [{ id: 1 }, { id: 2 }];
		const lookupConfig2 = { link: '/api/search' };
		const currentAccount2 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: true,
			paramName: 'workspace_ids'
		});
		const result2 = updateUrlsWithWorkspaceIds(workspaces2, lookupConfig2, currentAccount2);
		assert.strictEqual(result2, '/api/search?workspace_ids=1,2', 'Handles two workspaces correctly');

		// Test case 3: Three workspaces
		const workspaces3 = [{ id: 1 }, { id: 2 }, { id: 3 }];
		const lookupConfig3 = { link: '/api/search' };
		const currentAccount3 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: true,
			paramName: 'workspace_ids'
		});
		const result3 = updateUrlsWithWorkspaceIds(workspaces3, lookupConfig3, currentAccount3);
		assert.strictEqual(result3, '/api/search?workspace_ids=1,2,3', 'Handles three workspaces correctly');

		// Test case 4: Mixed workspace formats (objects and primitives)
		const workspaces4 = [{ id: 1 }, 2, { id: 3 }];
		const lookupConfig4 = { link: '/api/search' };
		const currentAccount4 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: true,
			paramName: 'workspace_ids'
		});
		const result4 = updateUrlsWithWorkspaceIds(workspaces4, lookupConfig4, currentAccount4);
		assert.strictEqual(result4, '/api/search?workspace_ids=1,2,3', 'Handles mixed workspace formats correctly');
	});

	test('updateUrlsWithWorkspaceIds handles all scenarios correctly', function(assert) {
		assert.expect(9);

		// Test case 1: No workspaces provided
		const lookupConfig1 = { link: '/lookup_choices?field_name=lf_users_11', data_source: 'custom_objects_1' };
		const currentAccount1 = { mode: WORKSPACE_STRATEGIES.MSP };
		const result1 = updateUrlsWithWorkspaceIds([], lookupConfig1, currentAccount1);
		assert.strictEqual(result1, '/lookup_choices?field_name=lf_users_11', 'Returns original link when no workspaces');

		// Test case 2: Workspace params should not be added
		const workspaces2 = [{ id: 1 }, { id: 2 }];
		const lookupConfig2 = { link: '/lookup_choices?field_name=lf_users_11', data_source: 'custom_objects_1' };
		const currentAccount2 = { mode: WORKSPACE_STRATEGIES.ITSM };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({ shouldAddWorkspaceParams: false });
		const result2 = updateUrlsWithWorkspaceIds(workspaces2, lookupConfig2, currentAccount2);
		assert.strictEqual(result2, '/lookup_choices?field_name=lf_users_11', 'Returns original link when shouldAddWorkspaceParams is false');

		// Test case 3: Workspace IDs should be appended
		const workspaces3 = [{ id: 1 }, { id: 2 }];
		const lookupConfig3 = { link: '/lookup_choices?field_name=lf_users_11', data_source: 'custom_objects_1' };
		const currentAccount3 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: true,
			paramName: 'belongs_to_workspace_id'
		});
		const result3 = updateUrlsWithWorkspaceIds(workspaces3, lookupConfig3, currentAccount3);
		assert.strictEqual(result3, '/lookup_choices?field_name=lf_users_11&belongs_to_workspace_id=1,2', 'Appends workspace IDs to URL');

		// Test case 4: Mixed workspace objects and IDs
		const workspaces4 = [1, { id: 2 }, 3];
		const lookupConfig4 = { link: '/lookup_choices?field_name=lf_users_11', data_source: 'custom_objects_1' };
		const currentAccount4 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: true,
			paramName: 'workspace_ids'
		});
		const result4 = updateUrlsWithWorkspaceIds(workspaces4, lookupConfig4, currentAccount4);
		assert.strictEqual(result4, '/lookup_choices?field_name=lf_users_11&workspace_ids=1,2,3', 'Handles mix of workspace objects and IDs');

		// Test case 5: SEARCH_QUERY.BELONGS_TO strategy (requesters)
		const workspaces5 = [{ id: 1 }, { id: 2 }];
		const lookupConfig5 = { link: '/api/search' };
		const currentAccount5 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: true,
			paramName: 'belongs_to_workspace_id'
		});
		const result5 = updateUrlsWithWorkspaceIds(workspaces5, lookupConfig5, currentAccount5, SEARCH_QUERY.BELONGS_TO);
		assert.strictEqual(result5, '/api/search?belongs_to_workspace_id=1,2', 'Handles BELONGS_TO search strategy via getWorkspaceUrlConfig');

		// Test case 6: SEARCH_QUERY.WORKSPACE_AS_PARAM strategy (locations)
		const workspaces6 = [{ id: 1 }, { id: 2 }];
		const lookupConfig6 = { link: '/api/search' };
		const currentAccount6 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: true,
			paramName: 'workspace_ids'
		});
		const result6 = updateUrlsWithWorkspaceIds(workspaces6, lookupConfig6, currentAccount6, SEARCH_QUERY.WORKSPACE_AS_PARAM);
		assert.strictEqual(result6, '/api/search?workspace_ids=1,2', 'Handles WORKSPACE_AS_PARAM search strategy via getWorkspaceUrlConfig');

		// Test case 7: SEARCH_QUERY.GLOBAL strategy (ITSM mode)
		const workspaces7 = [{ id: 1 }, { id: 2 }];
		const lookupConfig7 = { link: '/api/search' };
		const currentAccount7 = { mode: WORKSPACE_STRATEGIES.ITSM };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: false
		});
		const result7 = updateUrlsWithWorkspaceIds(workspaces7, lookupConfig7, currentAccount7, SEARCH_QUERY.GLOBAL);
		assert.strictEqual(result7, '/api/search', 'Returns original link for GLOBAL search strategy via getWorkspaceUrlConfig');

		// Test case 8: Unknown search strategy (no field config found)
		const workspaces8 = [{ id: 1 }, { id: 2 }];
		const lookupConfig8 = { link: '/api/search' };
		const currentAccount8 = { mode: WORKSPACE_STRATEGIES.MSP };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.returns({
			shouldAddWorkspaceParams: false
		});
		const result8 = updateUrlsWithWorkspaceIds(workspaces8, lookupConfig8, currentAccount8, 999); // Unknown strategy
		assert.strictEqual(result8, '/api/search', 'Returns original link for unknown search strategy');

		// Verify that getWorkspaceUrlConfig was called with correct parameters for searchStrategyForEntity
		assert.ok(MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspaceUrlConfig.calledWith({
			strategy: WORKSPACE_STRATEGIES.MSP,
			dataSource: undefined,
			searchStrategyForEntity: 999
		}), 'getWorkspaceUrlConfig called with searchStrategyForEntity parameter');
	});

	test('shouldShowWorkspaceForField handles all scenarios correctly', function(assert) {
		assert.expect(7);

		// Set up a single strategy config used across all assertions
		const originalStrategies = window.WORKSPACE_STRATEGIES;
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.MSP]: {
				module_fields_visibility: {
					default_requester_location_id: { name: 'locations' },
					default_test_field: { name: 'test_entity' },
					custom_field: { name: 'custom_entity', data_source: 'custom_objects_1' }
				},
				search: {
					locations: SEARCH_QUERY.WORKSPACE_AS_PARAM,
					test_entity: SEARCH_QUERY.GLOBAL,
					custom_entity: SEARCH_QUERY.WORKSPACE_AS_PARAM
				}
			}
		};

		// 1) No current account mode
		const result1 = shouldShowWorkspaceForField('test_field', null, {});
		assert.false(result1, 'Returns false when no account mode');

		// 2) Required default field (feature flag not needed)
		const currentAccount2 = { mode: WORKSPACE_STRATEGIES.MSP };
		const result2 = shouldShowWorkspaceForField('requester_location_id', null, currentAccount2);
		assert.true(result2, 'Returns true for required field');

		// 3) Non-required default field with GLOBAL strategy
		const currentAccount3 = {
			mode: WORKSPACE_STRATEGIES.MSP,
			hasTempFeature: sinon.stub().returns(true)
		};
		const result3 = shouldShowWorkspaceForField('test_field', null, currentAccount3);
		assert.false(result3, 'Returns false for global fields');

		// 4) Custom lookup field with non-global strategy
		const currentAccount4 = {
			mode: WORKSPACE_STRATEGIES.MSP,
			hasTempFeature: sinon.stub().returns(true)
		};
		const result4 = shouldShowWorkspaceForField('custom_field', 'custom_objects_1', currentAccount4);
		assert.true(result4, 'Returns true for custom field with non-global strategy');

		// 5) Feature flag disabled and field not required
		const currentAccount5 = {
			mode: WORKSPACE_STRATEGIES.MSP,
			hasTempFeature: sinon.stub().returns(false)
		};
		const result5 = shouldShowWorkspaceForField('non_required_field', null, currentAccount5);
		assert.false(result5, 'Returns false when feature flag disabled and field not required');

		const currentAccount6 = {
			mode: 'UNKNOWN_STRATEGY',
			hasTempFeature: sinon.stub().returns(true)
		};
		const result6 = shouldShowWorkspaceForField('any_field', null, currentAccount6);
		assert.true(result6, 'Returns true when strategy config is missing (field treated as non-global)');

		const currentAccount7 = {
			mode: WORKSPACE_STRATEGIES.MSP,
			hasTempFeature: sinon.stub().returns(true)
		};
		const result7 = shouldShowWorkspaceForField('missing_field', null, currentAccount7);
		assert.true(result7, 'Returns true when field visibility is missing (field treated as non-global)');

		// Restore
		window.WORKSPACE_STRATEGIES = originalStrategies;
	});

	test('formatOptionsWithWorkspace handles all scenarios correctly', function(assert) {
		assert.expect(4);

		const currentAccountMsp = {
			mode: WORKSPACE_STRATEGIES.MSP,
			hasTempFeature: (tempFeature) => {
				if(tempFeature === 'msp_ws_multi_select') {
					return true;
				}
				return false;
			}
		};

		const currentAccountItsm = { mode: WORKSPACE_STRATEGIES.ITSM };

		// Store original strategies
		const originalStrategies = window.WORKSPACE_STRATEGIES;

		// Test case 1: Simple format when workspace should not be shown
		const options1 = [
			{ id: 1, value: 'Option 1', workspace: { id: 1, name: 'Workspace 1' } },
			{ id: 2, name: 'Option 2', workspace: { id: 2, name: 'Workspace 2' } }
		];
		const config1 = [{ fieldName: 'requester_id' }];
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.ITSM]: {
				module_fields_visibility: {
					default_requester_id: { name: 'requesters' }
				},
				search: {
					requesters: SEARCH_QUERY.GLOBAL
				}
			}
		};
		const result1 = formatOptionsWithWorkspace('requester_id', options1, config1, currentAccountItsm);
		assert.deepEqual(
			result1.map(o => ({ id: o.id, value: o.value, workspaceId: o.workspace?.id })),
			[
				{ id: 1, value: 'Option 1', workspaceId: undefined },
				{ id: 2, value: 'Option 2', workspaceId: undefined }
			],
			'Returns simple format without workspace info'
		);

		// Test case 2: Include workspace info when required, exclude global workspace
		const options2 = [
			{ id: 1, value: 'Option 1', workspace: { id: 2, name: 'Workspace 1' } },
			{ id: 2, name: 'Option 2' }, // No workspace property initially
			{ id: 3, name: 'Option 3', workspace: { id: 3, name: 'Workspace 2' } }
		];
		const config2 = [{
			fieldName: 'requester_department_ids',
			fieldType: 'default_multi_lookup'
		}];
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.MSP]: {
				module_fields_visibility: {
					default_requester_department_ids: { name: 'departments' }
				},
				search: {
					departments: SEARCH_QUERY.WORKSPACE_AS_PARAM
				}
			}
		};
		const result2 = formatOptionsWithWorkspace('requester_department_ids', options2, config2, currentAccountMsp);
		assert.deepEqual(
			result2.map(o => ({ id: o.id, value: o.value, workspaceId: o.workspace?.id })),
			[
				{ id: 1, value: 'Option 1', workspaceId: 2 },
				{ id: 2, value: 'Option 2', workspaceId: undefined },
				{ id: 3, value: 'Option 3', workspaceId: 3 }
			],
			'Includes workspace id when provided; leaves undefined when not available'
		);

		// Test case 3: Custom lookup fields
		const options3 = [
			{ id: 1, name: 'Custom Item 1', workspace: { id: 1, name: 'Workspace 1' } }
		];
		const config3 = [{
			fieldName: 'custom_field',
			fieldType: 'custom_lookup',
			lookupConfig: { data_source: 1 }
		}];
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.MSP]: {
				module_fields_visibility: {
					custom_lookup_field: { name: 'custom_entity', data_source: 1 }
				},
				search: {
					custom_entity: SEARCH_QUERY.WORKSPACE_AS_PARAM
				}
			}
		};
		const result3 = formatOptionsWithWorkspace('custom_field', options3, config3, currentAccountMsp);
		assert.deepEqual(
			result3.map(o => ({ id: o.id, value: o.value, workspaceId: o.workspace?.id })),
			[
				{ id: 1, value: 'Custom Item 1', workspaceId: undefined }
			],
			'Handles custom lookup fields correctly'
		);
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.ITSM]: {
				module_fields_visibility: {
					default_requester_id: { name: 'requesters' }
				},
				search: {
					requesters: SEARCH_QUERY.GLOBAL
				}
			}
		};

		// Test case 5: Alternative workspace properties
		const options5 = [
			{ id: 1, name: 'Option 1', workspaces: [{ id: 2, name: 'Workspace 1' }] },
			{ id: 2, name: 'Option 2', belongs_to_workspaces: [{ id: 3, name: 'Workspace 2' }] }
		];
		const config5 = [{
			fieldName: 'requester_location_id',
			fieldType: 'custom_multi_lookup',
			lookupConfig: { data_source: 1 }
		}];
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.MSP]: {
				module_fields_visibility: {
					requester_location_id: { name: 'locations', data_source: 1 }
				},
				search: {
					locations: SEARCH_QUERY.WORKSPACE_AS_PARAM
				}
			}
		};
		const result5 = formatOptionsWithWorkspace('requester_location_id', options5, config5, currentAccountMsp);
		assert.deepEqual(
			result5.map(o => ({ id: o.id, value: o.value, workspaceId: o.workspace?.id })),
			[
				{ id: 1, value: 'Option 1', workspaceId: 2 },
				{ id: 2, value: 'Option 2', workspaceId: 3 }
			],
			'Handles workspaces and belongs_to_workspaces properties minimally'
		);
		window.WORKSPACE_STRATEGIES = {
			[WORKSPACE_STRATEGIES.MSP]: {
				module_fields_visibility: {
					requester_location_id: { name: 'locations', data_source: 1 }
				},
				search: {
					locations: SEARCH_QUERY.WORKSPACE_AS_PARAM
				}
			}
		};

		// Restore
		window.WORKSPACE_STRATEGIES = originalStrategies;
	});

	test('shouldIncludeDataSourceForField correctly applies strategy and module rules', function(assert) {
		const mspAccount = { mode: WORKSPACE_STRATEGIES.MSP };
		const itsmAccount = { mode: WORKSPACE_STRATEGIES.ITSM };

		// MSP: location and non-location should both be included
		assert.true(shouldIncludeDataSourceForField(1, mspAccount), 'location data source should be included for MSP');
		assert.true(shouldIncludeDataSourceForField(6, mspAccount), 'non-location data source should be included for MSP');

		// ITSM: location should not be included, non-location should be included
		assert.false(shouldIncludeDataSourceForField(1, itsmAccount), 'location data source should not be included for ITSM');
		assert.true(shouldIncludeDataSourceForField(6, itsmAccount), 'non-location data source should be included for ITSM');

		// Edge cases: when account is missing or invalid, default to including
		assert.true(shouldIncludeDataSourceForField(1, null), 'returns true when no account provided');
		assert.true(shouldIncludeDataSourceForField(1, {}), 'returns true when no account mode provided');
		assert.true(shouldIncludeDataSourceForField(1, { mode: 'invalid' }), 'returns true for invalid strategy');
	});

	test('resetFieldValuesByWorkspace skips custom lookup with unknown data source', function(assert) {
		assert.expect(2);
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspacesOfField.resetHistory && MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspacesOfField.resetHistory();

		const workspaces = [{ id: 1 }];
		const model = {};
		model.custom_field_id = [
			{ id: 1, name: 'X', workspace: { id: 1 } },
			{ id: 2, name: 'Y', workspace: { id: 2 } }
		];
		const fields = [{ fieldName: 'custom_field_id', fieldType: 'custom_lookup', lookupConfig: { data_source: 999 } }];
		const currentAccount = { mode: WORKSPACE_STRATEGIES.MSP };

		resetFieldValuesByWorkspace(workspaces, model, fields, currentAccount);

		assert.deepEqual(model.custom_field_id.map(o => o.id), [1, 2], 'Model values remain unchanged for unknown data source');
					assert.strictEqual(MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspacesOfField.callCount, 0, 'getWorkspacesOfField is not called for unknown data source');
	});

	test('resetFieldValuesByWorkspace logs warning for invalid model/propertyName combination', function(assert) {
		assert.expect(2);
		const warnStub = sinon.stub(console, 'warn');

		const workspaces = [{ id: 1 }];
		// Use a numeric fieldName so propertyName is a number, which should trigger the invalid property branch
		const fields = [{ fieldName: 123, fieldType: 'default_department' }];
		const currentAccount = { mode: WORKSPACE_STRATEGIES.MSP };

		const model = { 123: [ { id: 1, workspace: { id: 1 } }, { id: 2, workspace: { id: 2 } } ] };
		MOCK_WORKSPACE_STRATEGIES_UTILS.getWorkspacesOfField.returns([1]);

		resetFieldValuesByWorkspace(workspaces, model, fields, currentAccount);

		assert.ok(warnStub.calledWithMatch(/Invalid model or property name/), 'Logs invalid model/propertyName warning');
		assert.deepEqual(model[123].map(o => o.id), [1, 2], 'Model values remain unchanged when propertyName is not a string/symbol');

		warnStub.restore();
	});

	test('shouldIncludeDataSourceForField edge cases', function(assert) {
		const mspAccount = { mode: WORKSPACE_STRATEGIES.MSP };
		const itsmAccount = { mode: WORKSPACE_STRATEGIES.ITSM };

		assert.false(shouldIncludeDataSourceForField(null, mspAccount), 'returns false when dataSource is falsy');
		assert.true(shouldIncludeDataSourceForField(1, itsmAccount, 'change'), 'returns true for change module even in ITSM for location field');
	});

	test('getWorkspaceIdFromPath returns workspace ID from URL path', function(assert) {
		window.location.pathname = '/ws/42/admin/home';
		assert.strictEqual(getWorkspaceIdFromPath(), 42, 'extracts workspace ID from path');
	});

	test('getWorkspaceIdFromPath returns null when path has no workspace segment', function(assert) {
		window.location.pathname = '/admin/home';
		assert.strictEqual(getWorkspaceIdFromPath(), null, 'returns null when no /ws/<id> in path');
	});

});
