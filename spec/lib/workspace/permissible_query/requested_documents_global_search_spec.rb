# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspace::PermissibleQuery::RequestedDocumentsGlobalSearch, type: :service do
  describe '#build' do
    def test_query_build(user_id:, scopes:, privileged_cache:, expected_query:)
      user = instance_double(User, id: user_id)

      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with('requested_document', :view_requested_document)
        .and_return(scopes)
      allow(user).to receive(:privileged_workspace_from_cache)
        .and_return(privileged_cache)

      result = described_class.build(user)
      expect(result&.query).to eq(expected_query)
    end

    context 'all scope' do
      it 'returns query with restricted:false when no restricted privilege' do
        test_query_build(
          user_id: 123,
          scopes: { 'all' => { ws: [1, 2] } },
          privileged_cache: { view_requested_document: [1, 2], view_requested_document_restricted: [] },
          expected_query: '((user_id:123 AND workspace_id:1,2) OR (((workspace_id:1,2)) AND (workspace_id:1,2 AND restricted: false)))'
        )
      end

      it 'returns query with OR condition for partial restricted workspaces' do
        test_query_build(
          user_id: 456,
          scopes: { 'all' => { ws: [1, 2, 3] } },
          privileged_cache: { view_requested_document: [1, 2, 3], view_requested_document_restricted: [1] },
          expected_query: '((user_id:456 AND workspace_id:1,2,3) OR (((workspace_id:1,2,3)) AND (workspace_id:1 OR (workspace_id:1,2,3 AND restricted: false))))'
        )
      end
    end

    context 'group scope' do
      it 'returns query with restricted:false when no restricted privilege' do
        test_query_build(
          user_id: 789,
          scopes: { 'group' => { ws: [3, 4], gp: [10, 20] } },
          privileged_cache: { view_requested_document: [3, 4], view_requested_document_restricted: [] },
          expected_query: '((user_id:789 AND workspace_id:3,4) OR ((((group_id:10,20 OR owner_id:789) AND workspace_id:3,4)) AND (workspace_id:3,4 AND restricted: false)))'
        )
      end

      it 'returns query with OR condition for partial restricted workspaces' do
        test_query_build(
          user_id: 890,
          scopes: { 'group' => { ws: [3, 4, 5], gp: [15, 25] } },
          privileged_cache: { view_requested_document: [3, 4, 5], view_requested_document_restricted: [3] },
          expected_query: '((user_id:890 AND workspace_id:3,4,5) OR ((((group_id:15,25 OR owner_id:890) AND workspace_id:3,4,5)) AND (workspace_id:3 OR (workspace_id:3,4,5 AND restricted: false))))'
        )
      end
    end

    context 'assigned scope' do
      it 'returns query with restricted:false when no restricted privilege' do
        test_query_build(
          user_id: 111,
          scopes: { 'assigned' => { ws: [5, 6] } },
          privileged_cache: { view_requested_document: [5, 6], view_requested_document_restricted: [] },
          expected_query: '((user_id:111 AND workspace_id:5,6) OR (((owner_id:111 AND workspace_id:5,6)) AND (workspace_id:5,6 AND restricted: false)))'
        )
      end

      it 'returns query with OR condition for partial restricted workspaces' do
        test_query_build(
          user_id: 222,
          scopes: { 'assigned' => { ws: [7, 8, 9] } },
          privileged_cache: { view_requested_document: [7, 8, 9], view_requested_document_restricted: [7] },
          expected_query: '((user_id:222 AND workspace_id:7,8,9) OR (((owner_id:222 AND workspace_id:7,8,9)) AND (workspace_id:7 OR (workspace_id:7,8,9 AND restricted: false))))'
        )
      end
    end

    context 'mixed scopes' do
      it 'combines all and group scopes with OR' do
        test_query_build(
          user_id: 333,
          scopes: { 'all' => { ws: [1, 2] }, 'group' => { ws: [3, 4], gp: [15, 25] } },
          privileged_cache: { view_requested_document: [1, 2, 3, 4], view_requested_document_restricted: [] },
          expected_query: '((user_id:333 AND workspace_id:1,2,3,4) OR (((workspace_id:1,2) OR ((group_id:15,25 OR owner_id:333) AND workspace_id:3,4)) AND (workspace_id:1,2,3,4 AND restricted: false)))'
        )
      end

      it 'combines all and assigned scopes with OR' do
        test_query_build(
          user_id: 444,
          scopes: { 'all' => { ws: [1, 2] }, 'assigned' => { ws: [5, 6] } },
          privileged_cache: { view_requested_document: [1, 2, 5, 6], view_requested_document_restricted: [] },
          expected_query: '((user_id:444 AND workspace_id:1,2,5,6) OR (((workspace_id:1,2) OR (owner_id:444 AND workspace_id:5,6)) AND (workspace_id:1,2,5,6 AND restricted: false)))'
        )
      end

      it 'combines group and assigned scopes with OR' do
        test_query_build(
          user_id: 555,
          scopes: { 'group' => { ws: [3, 4], gp: [10, 20] }, 'assigned' => { ws: [7, 8] } },
          privileged_cache: { view_requested_document: [3, 4, 7, 8], view_requested_document_restricted: [] },
          expected_query: '((user_id:555 AND workspace_id:3,4,7,8) OR ((((group_id:10,20 OR owner_id:555) AND workspace_id:3,4) OR (owner_id:555 AND workspace_id:7,8)) AND (workspace_id:3,4,7,8 AND restricted: false)))'
        )
      end

      it 'combines all three scopes with OR' do
        test_query_build(
          user_id: 666,
          scopes: { 'all' => { ws: [1, 2] }, 'group' => { ws: [3, 4], gp: [10, 20] }, 'assigned' => { ws: [7, 8] } },
          privileged_cache: { view_requested_document: [1, 2, 3, 4, 7, 8], view_requested_document_restricted: [1] },
          expected_query: '((user_id:666 AND workspace_id:1,2,3,4,7,8) OR (((workspace_id:1,2) OR ((group_id:10,20 OR owner_id:666) AND workspace_id:3,4) OR (owner_id:666 AND workspace_id:7,8)) AND (workspace_id:1 OR (workspace_id:1,2,3,4,7,8 AND restricted: false))))'
        )
      end
    end

    context 'edge cases' do
      it 'returns query without restricted condition when all workspaces are restricted' do
        test_query_build(
          user_id: 777,
          scopes: { 'all' => { ws: [1, 2] } },
          privileged_cache: { view_requested_document: [1, 2], view_requested_document_restricted: [1, 2] },
          expected_query: '((user_id:777 AND workspace_id:1,2) OR (workspace_id:1,2))'
        )
      end

      it 'handles single workspace' do
        test_query_build(
          user_id: 888,
          scopes: { 'all' => { ws: [1] } },
          privileged_cache: { view_requested_document: [1], view_requested_document_restricted: [] },
          expected_query: '((user_id:888 AND workspace_id:1) OR (((workspace_id:1)) AND (workspace_id:1 AND restricted: false)))'
        )
      end

      it 'handles single group' do
        test_query_build(
          user_id: 999,
          scopes: { 'group' => { ws: [3], gp: [10] } },
          privileged_cache: { view_requested_document: [3], view_requested_document_restricted: [] },
          expected_query: '((user_id:999 AND workspace_id:3) OR ((((group_id:10 OR owner_id:999) AND workspace_id:3)) AND (workspace_id:3 AND restricted: false)))'
        )
      end

      it 'handles group with zero ID for unassigned documents' do
        test_query_build(
          user_id: 1001,
          scopes: { 'group' => { ws: [3, 4], gp: [0, 10, 20] } },
          privileged_cache: { view_requested_document: [3, 4], view_requested_document_restricted: [] },
          expected_query: '((user_id:1001 AND workspace_id:3,4) OR ((((group_id:0,10,20 OR owner_id:1001) AND workspace_id:3,4)) AND (workspace_id:3,4 AND restricted: false)))'
        )
      end

      it 'handles multiple restricted workspaces' do
        test_query_build(
          user_id: 1002,
          scopes: { 'all' => { ws: [1, 2, 3, 4] } },
          privileged_cache: { view_requested_document: [1, 2, 3, 4], view_requested_document_restricted: [1, 2] },
          expected_query: '((user_id:1002 AND workspace_id:1,2,3,4) OR (((workspace_id:1,2,3,4)) AND (workspace_id:1,2 OR (workspace_id:1,2,3,4 AND restricted: false))))'
        )
      end

      it 'handles nil privileged_workspace_from_cache values' do
        test_query_build(
          user_id: 1003,
          scopes: { 'all' => { ws: [1, 2] } },
          privileged_cache: { view_requested_document: nil, view_requested_document_restricted: nil },
          expected_query: '(workspace_id:1,2)'
        )
      end

      it 'handles empty workspace arrays' do
        test_query_build(
          user_id: 1004,
          scopes: { 'all' => { ws: [] } },
          privileged_cache: { view_requested_document: [], view_requested_document_restricted: [] },
          expected_query: nil
        )
      end

      it 'handles empty cache hash' do
        test_query_build(
          user_id: 1005,
          scopes: { 'all' => { ws: [1, 2] } },
          privileged_cache: {},
          expected_query: '(workspace_id:1,2)'
        )
      end
    end
  end
end
