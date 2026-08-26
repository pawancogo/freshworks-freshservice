import { module, test } from 'qunit';
import { addAttributesToJson } from 'freshservice/utils/serializer-utils/serializer-util'

module('Unit | Utility | serializer-utils | serializer-util', function() {

	test('should correctly add attributes from snapshot to json', function(assert) {
        const json = {};
        const snapshot = {
          record: {
            visibility: "public",
            workspaceIds: [1, 2, 3],
            manageByGroupIds: [101, 102],
            requesterGroupIds: [201, 202],
            groupIds: [301, 302],
            departmentIds: [401, 402],
            approvalSettings: { autoApprove: true }
          }
        };

        const forcedAttributes = [
          'visibility',
          'workspaceIds',
          'manageByGroupIds',
          'requesterGroupIds',
          'groupIds',
          'departmentIds',
          'approvalSettings'
        ];

        const result = addAttributesToJson({ json, snapshot, forcedAttributes });

        const expectedJson = {
          visibility: "public",
          workspace_ids: [1, 2, 3],
          manage_by_group_ids: [101, 102],
          requester_group_ids: [201, 202],
          group_ids: [301, 302],
          department_ids: [401, 402],
          approval_settings: { autoApprove: true }
        };

        assert.deepEqual(result, expectedJson, 'The JSON object should contain the expected attributes.');
      });

      test('should skip fields not present in snapshot record', function(assert) {
        const json = {};
        const snapshot = {
          record: {
            visibility: "private"
            // Some fields like workspaceIds, manageByGroupIds, etc., are missing
          }
        };

        const forcedAttributes = [
          'visibility',
          'workspaceIds',
          'manageByGroupIds'
        ];

        const result = addAttributesToJson({ json, snapshot, forcedAttributes });

        const expectedJson = {
          visibility: "private"
          // No workspaceIds or manageByGroupIds since they don't exist in snapshot.record
        };

        assert.deepEqual(result, expectedJson, 'Fields not present in snapshot.record should be skipped.');
      });

});
