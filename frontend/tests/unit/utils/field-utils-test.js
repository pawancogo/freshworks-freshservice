import { module, test } from 'qunit';
import fieldUtils from 'freshservice/utils/field-utils';
import { NEW_BOARD_FORM_SCHEMA } from 'freshservice/constants/board/form-schemas';
import { setupTest } from 'ember-qunit';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

module('Unit | Utility | field-utils', function(hooks) {
  setupTest(hooks);
  test('it should set owner_id correctly when responderId is in the form', function(assert) {
    let model = { responderId: 123 };
    let config = { fieldsToAddQueryParams: ['owner_id'] };

    let result = fieldUtils.modifySearchQuery(config, '', '', model);

    assert.ok(result.url.includes('field_hash[owner_id]=123'), 'The owner_id is set correctly in the URL');
  });

  test('it should not set owner_id if responderId is not present', function(assert) {
    let model = {};
    let config = { fieldsToAddQueryParams: ['owner_id'] };

    let result = fieldUtils.modifySearchQuery(config, '', '', model);

    assert.notOk(result.url.includes('field_hash[owner_id]=123'), 'The owner_id is not set');
  });

  test('covers NEW_BOARD_FORM_SCHEMA: multi_local workspace case', function(assert) {
    stubCurrentUser({ isAdmin: true, groups: [1], privileges: ['manage_agents'] });
    const currentUserService = this.owner.lookup('service:current-user');

    const agentGroupService = { groups: [{ id: '1', name: 'Group A' }] };
    const moduleFieldsService = { getModuleFieldLabel() { return 'Status'; } };
    const workspaceData = { type: 'multi_local', label: 'All agents in selected workspaces' };

    const schema = NEW_BOARD_FORM_SCHEMA(agentGroupService, currentUserService, moduleFieldsService, workspaceData);

    assert.strictEqual(schema.fields[1].name, 'visibility', 'Visibility field inserted at index 1');
    assert.deepEqual(
      schema.fields[1].getChoices[1],
      { id: '5', label: 'All agents in selected workspaces', translated: true },
      'Multi-local workspace maps to id 5'
    );
  });

  test('processTPCRFilterPayload should delete workspace property when workspace.id equals GLOBAL_WORKSPACE_DISPLAY_ID', function(assert) {
    // Mock current account
    const currentAccount = {
      mode: 'itsm',
      hasTempFeature: () => false
    };

    // Mock custom lookup unassigned object
    const customLookupUnassigned = {
      id: -1,
      name: 'Unassigned'
    };

    // Create payload with proper structure
    const payload = {
      meta: {
        agent_id: [
          {
            id: 1,
            name: 'Agent 1',
            workspace: { id: 1 } // GLOBAL_WORKSPACE_DISPLAY_ID is 1
          },
          {
            id: 2,
            name: 'Agent 2',
            workspace: { id: 2 } // Different workspace ID
          }
        ]
      },
      query_hash: [
        {
          condition: 'agent_id',
          value: []
        }
      ]
    };

    // Call the function with proper parameters
    fieldUtils.processTPCRFilterPayload(payload, customLookupUnassigned, false, null, null, null, null, currentAccount);

    // Assert that workspace property was deleted from the choice with GLOBAL_WORKSPACE_DISPLAY_ID
    const agentChoices = payload.meta.agent_id;
    const globalChoice = agentChoices.find(choice => choice.id === 1);
    const otherChoice = agentChoices.find(choice => choice.id === 2);

    assert.notOk(globalChoice.workspace, 'Workspace property should be deleted when workspace.id equals GLOBAL_WORKSPACE_DISPLAY_ID (1)');
    assert.ok(otherChoice.workspace, 'Workspace property should remain for other workspace IDs');
    assert.strictEqual(otherChoice.workspace.id, 2, 'Other workspace ID should be preserved');
  });

	test('modifyTPCRFilterQueryHash should handle undefined sourceData gracefully', function(assert) {
    // Mock custom lookup unassigned object
    const customLookupUnassigned = {
      id: -1,
      name: 'Unassigned'
    };

    // Create lookupSourceData with missing entry for a choice
    const lookupSourceData = {
      'agent_datasource': {
        '1': { id: 1, value: 'Agent 1' }
        // Missing entry for choice '2' - this will make sourceData undefined
      }
    };

    // Create query hash with a choice that doesn't exist in lookupSourceData
    const queryHash = [
      {
        datasource: 'agent_datasource',
        value: ['1', '2'] // '2' will have undefined sourceData
      }
    ];

    // Mock other required parameters
    const payloadMeta = {};
    const currentUser = { userId: 123 };
    const intl = { t: (key) => key };
    const moment = { moment: (date) => ({ locale: () => ({ toISOString: () => date }) }) };
    const module = 'ticket';
    const currentAccount = { mode: 'itsm' };

    // Call the function
    fieldUtils.modifyTPCRFilterQueryHash(queryHash, payloadMeta, customLookupUnassigned, lookupSourceData, currentUser, intl, moment, module, currentAccount);

    // Assert that the function handles undefined sourceData gracefully
    // Only the choice with valid sourceData should be included in the result
    assert.strictEqual(queryHash[0].value.length, 1, 'Should only include choices with valid sourceData');
    assert.deepEqual(queryHash[0].value[0], { id: 1, value: 'Agent 1' }, 'Should include the valid choice');
  });

  test('modifyTPCRFilterQueryHash should handle choice === unassignedId', function(assert) {
    // Mock custom lookup unassigned object
    const customLookupUnassigned = {
      id: -1,
      name: 'Unassigned'
    };

    // Create lookupSourceData
    const lookupSourceData = {
      'agent_datasource': {
        '1': { id: 1, value: 'Agent 1' }
      }
    };

    // Create query hash with unassignedId as one of the choices
    // unassignedId is String(customLookupUnassigned.id) which is "-1"
    const queryHash = [
      {
        datasource: 'agent_datasource',
        value: ['1', '-1'] // '-1' is the unassignedId
      }
    ];

    // Mock other required parameters
    const payloadMeta = {};
    const currentUser = { userId: 123 };
    const intl = { t: (key) => key };
    const moment = { moment: (date) => ({ locale: () => ({ toISOString: () => date }) }) };
    const module = 'ticket';
    const currentAccount = { mode: 'itsm' };

    // Call the function
    fieldUtils.modifyTPCRFilterQueryHash(queryHash, payloadMeta, customLookupUnassigned, lookupSourceData, currentUser, intl, moment, module, currentAccount);

    // Assert that unassignedId choice is replaced with customLookupUnassigned object
    assert.strictEqual(queryHash[0].value.length, 2, 'Should include both valid choice and unassigned choice');
    assert.deepEqual(queryHash[0].value[0], { id: 1, value: 'Agent 1' }, 'Should include the valid choice');
    assert.deepEqual(queryHash[0].value[1], customLookupUnassigned, 'Should replace unassignedId with customLookupUnassigned object');
  });

});
