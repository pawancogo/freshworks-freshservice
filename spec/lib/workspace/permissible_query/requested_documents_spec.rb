# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workspace::PermissibleQuery::RequestedDocuments, type: :helper do
  describe '.build' do
    def test_query_build(user_id:, scopes:, privileged_cache:, expected_query:, privilege: :view_requested_document)
      user = instance_double(User, id: user_id)

      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with('requested_document', privilege)
        .and_return(scopes)
      allow(user).to receive(:privileged_workspace_from_cache)
        .and_return(privileged_cache)

      result = described_class.build(user, privilege)
      expect(result).to eq(expected_query)
    end

    context 'all scope' do
      it 'returns query with restricted condition when no restricted privilege' do
        test_query_build(
          user_id: 123,
          scopes: { all: { ws: [1, 2] } },
          privileged_cache: { view_requested_document: [1, 2], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '123' AND catalog_requested_documents.workspace_id IN ('1','2')) OR ((catalog_requested_documents.workspace_id in ('1','2'))) AND (catalog_requested_documents.workspace_id IN ('1','2') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'returns query with OR condition for partial restricted workspaces' do
        test_query_build(
          user_id: 456,
          scopes: { all: { ws: [1, 2, 3] } },
          privileged_cache: { view_requested_document: [1, 2, 3], view_requested_document_restricted: [1] },
          expected_query: "((catalog_requested_documents.user_id = '456' AND catalog_requested_documents.workspace_id IN ('1','2','3')) OR ((catalog_requested_documents.workspace_id in ('1','2','3'))) AND ((catalog_requested_documents.workspace_id IN ('1')) OR (catalog_requested_documents.workspace_id IN ('1','2','3') AND (catalog_requested_documents.restricted = FALSE))))"
        )
      end

      it 'returns query without restricted condition when all workspaces have restricted privilege' do
        test_query_build(
          user_id: 457,
          scopes: { all: { ws: [1, 2] } },
          privileged_cache: { view_requested_document: [1, 2], view_requested_document_restricted: [1, 2] },
          expected_query: "((catalog_requested_documents.user_id = '457' AND catalog_requested_documents.workspace_id IN ('1','2')) OR (catalog_requested_documents.workspace_id in ('1','2')))"
        )
      end
    end

    context 'group scope' do
      it 'returns query with restricted condition when no restricted privilege' do
        test_query_build(
          user_id: 789,
          scopes: { group: { ws: [3, 4], gp: [10, 20] } },
          privileged_cache: { view_requested_document: [3, 4], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '789' AND catalog_requested_documents.workspace_id IN ('3','4')) OR (((catalog_requested_documents.group_id in ('0','10','20') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '789')) AND catalog_requested_documents.workspace_id in ('3','4'))) AND (catalog_requested_documents.workspace_id IN ('3','4') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'returns query with OR condition for partial restricted workspaces' do
        test_query_build(
          user_id: 890,
          scopes: { group: { ws: [3, 4, 5], gp: [15, 25] } },
          privileged_cache: { view_requested_document: [3, 4, 5], view_requested_document_restricted: [3] },
          expected_query: "((catalog_requested_documents.user_id = '890' AND catalog_requested_documents.workspace_id IN ('3','4','5')) OR (((catalog_requested_documents.group_id in ('0','15','25') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '890')) AND catalog_requested_documents.workspace_id in ('3','4','5'))) AND ((catalog_requested_documents.workspace_id IN ('3')) OR (catalog_requested_documents.workspace_id IN ('3','4','5') AND (catalog_requested_documents.restricted = FALSE))))"
        )
      end

      it 'returns query without restricted condition when all workspaces have restricted privilege' do
        test_query_build(
          user_id: 891,
          scopes: { group: { ws: [3, 4], gp: [10, 20] } },
          privileged_cache: { view_requested_document: [3, 4], view_requested_document_restricted: [3, 4] },
          expected_query: "((catalog_requested_documents.user_id = '891' AND catalog_requested_documents.workspace_id IN ('3','4')) OR ((catalog_requested_documents.group_id in ('0','10','20') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '891')) AND catalog_requested_documents.workspace_id in ('3','4')))"
        )
      end
    end

    context 'assigned scope' do
      it 'returns query with restricted condition when no restricted privilege' do
        test_query_build(
          user_id: 111,
          scopes: { assigned: { ws: [5, 6] } },
          privileged_cache: { view_requested_document: [5, 6], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '111' AND catalog_requested_documents.workspace_id IN ('5','6')) OR ((catalog_requested_documents.owner_id = '111' AND catalog_requested_documents.workspace_id in ('5','6'))) AND (catalog_requested_documents.workspace_id IN ('5','6') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'returns query with OR condition for partial restricted workspaces' do
        test_query_build(
          user_id: 222,
          scopes: { assigned: { ws: [7, 8, 9] } },
          privileged_cache: { view_requested_document: [7, 8, 9], view_requested_document_restricted: [7] },
          expected_query: "((catalog_requested_documents.user_id = '222' AND catalog_requested_documents.workspace_id IN ('7','8','9')) OR ((catalog_requested_documents.owner_id = '222' AND catalog_requested_documents.workspace_id in ('7','8','9'))) AND ((catalog_requested_documents.workspace_id IN ('7')) OR (catalog_requested_documents.workspace_id IN ('7','8','9') AND (catalog_requested_documents.restricted = FALSE))))"
        )
      end

      it 'returns query without restricted condition when all workspaces have restricted privilege' do
        test_query_build(
          user_id: 223,
          scopes: { assigned: { ws: [5, 6] } },
          privileged_cache: { view_requested_document: [5, 6], view_requested_document_restricted: [5, 6] },
          expected_query: "((catalog_requested_documents.user_id = '223' AND catalog_requested_documents.workspace_id IN ('5','6')) OR (catalog_requested_documents.owner_id = '223' AND catalog_requested_documents.workspace_id in ('5','6')))"
        )
      end
    end

    context 'mixed scopes' do
      it 'combines all and group scopes with OR' do
        test_query_build(
          user_id: 333,
          scopes: { all: { ws: [1, 2] }, group: { ws: [3, 4], gp: [15, 25] } },
          privileged_cache: { view_requested_document: [1, 2, 3, 4], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '333' AND catalog_requested_documents.workspace_id IN ('1','2','3','4')) OR ((catalog_requested_documents.workspace_id in ('1','2')) OR ((catalog_requested_documents.group_id in ('0','15','25') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '333')) AND catalog_requested_documents.workspace_id in ('3','4'))) AND (catalog_requested_documents.workspace_id IN ('1','2','3','4') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'combines all and assigned scopes with OR' do
        test_query_build(
          user_id: 444,
          scopes: { all: { ws: [1, 2] }, assigned: { ws: [5, 6] } },
          privileged_cache: { view_requested_document: [1, 2, 5, 6], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '444' AND catalog_requested_documents.workspace_id IN ('1','2','5','6')) OR ((catalog_requested_documents.workspace_id in ('1','2')) OR (catalog_requested_documents.owner_id = '444' AND catalog_requested_documents.workspace_id in ('5','6'))) AND (catalog_requested_documents.workspace_id IN ('1','2','5','6') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'combines group and assigned scopes with OR' do
        test_query_build(
          user_id: 555,
          scopes: { group: { ws: [3, 4], gp: [10, 20] }, assigned: { ws: [7, 8] } },
          privileged_cache: { view_requested_document: [3, 4, 7, 8], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '555' AND catalog_requested_documents.workspace_id IN ('3','4','7','8')) OR (((catalog_requested_documents.group_id in ('0','10','20') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '555')) AND catalog_requested_documents.workspace_id in ('3','4')) OR (catalog_requested_documents.owner_id = '555' AND catalog_requested_documents.workspace_id in ('7','8'))) AND (catalog_requested_documents.workspace_id IN ('3','4','7','8') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'combines all three scopes with OR' do
        test_query_build(
          user_id: 666,
          scopes: { all: { ws: [1, 2] }, group: { ws: [3, 4], gp: [10, 20] }, assigned: { ws: [7, 8] } },
          privileged_cache: { view_requested_document: [1, 2, 3, 4, 7, 8], view_requested_document_restricted: [1] },
          expected_query: "((catalog_requested_documents.user_id = '666' AND catalog_requested_documents.workspace_id IN ('1','2','3','4','7','8')) OR ((catalog_requested_documents.workspace_id in ('1','2')) OR ((catalog_requested_documents.group_id in ('0','10','20') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '666')) AND catalog_requested_documents.workspace_id in ('3','4')) OR (catalog_requested_documents.owner_id = '666' AND catalog_requested_documents.workspace_id in ('7','8'))) AND ((catalog_requested_documents.workspace_id IN ('1')) OR (catalog_requested_documents.workspace_id IN ('1','2','3','4','7','8') AND (catalog_requested_documents.restricted = FALSE))))"
        )
      end
    end

    context 'edge cases' do
      it 'returns query without restricted condition when all workspaces are restricted' do
        test_query_build(
          user_id: 777,
          scopes: { all: { ws: [1, 2] } },
          privileged_cache: { view_requested_document: [1, 2], view_requested_document_restricted: [1, 2] },
          expected_query: "((catalog_requested_documents.user_id = '777' AND catalog_requested_documents.workspace_id IN ('1','2')) OR (catalog_requested_documents.workspace_id in ('1','2')))"
        )
      end

      it 'handles single workspace' do
        test_query_build(
          user_id: 888,
          scopes: { all: { ws: [1] } },
          privileged_cache: { view_requested_document: [1], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '888' AND catalog_requested_documents.workspace_id IN ('1')) OR ((catalog_requested_documents.workspace_id in ('1'))) AND (catalog_requested_documents.workspace_id IN ('1') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'handles single workspace with full restricted privilege' do
        test_query_build(
          user_id: 889,
          scopes: { all: { ws: [1] } },
          privileged_cache: { view_requested_document: [1], view_requested_document_restricted: [1] },
          expected_query: "((catalog_requested_documents.user_id = '889' AND catalog_requested_documents.workspace_id IN ('1')) OR (catalog_requested_documents.workspace_id in ('1')))"
        )
      end

      it 'handles single group' do
        test_query_build(
          user_id: 999,
          scopes: { group: { ws: [3], gp: [10] } },
          privileged_cache: { view_requested_document: [3], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '999' AND catalog_requested_documents.workspace_id IN ('3')) OR (((catalog_requested_documents.group_id in ('0','10') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '999')) AND catalog_requested_documents.workspace_id in ('3'))) AND (catalog_requested_documents.workspace_id IN ('3') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'handles single group with full restricted privilege' do
        test_query_build(
          user_id: 1000,
          scopes: { group: { ws: [3], gp: [10] } },
          privileged_cache: { view_requested_document: [3], view_requested_document_restricted: [3] },
          expected_query: "((catalog_requested_documents.user_id = '1000' AND catalog_requested_documents.workspace_id IN ('3')) OR ((catalog_requested_documents.group_id in ('0','10') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '1000')) AND catalog_requested_documents.workspace_id in ('3')))"
        )
      end

      it 'handles group with zero ID for unassigned documents' do
        test_query_build(
          user_id: 1001,
          scopes: { group: { ws: [3, 4], gp: [0, 10, 20] } },
          privileged_cache: { view_requested_document: [3, 4], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '1001' AND catalog_requested_documents.workspace_id IN ('3','4')) OR (((catalog_requested_documents.group_id in ('0','0','10','20') OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = '1001')) AND catalog_requested_documents.workspace_id in ('3','4'))) AND (catalog_requested_documents.workspace_id IN ('3','4') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'handles multiple restricted workspaces' do
        test_query_build(
          user_id: 1002,
          scopes: { all: { ws: [1, 2, 3, 4] } },
          privileged_cache: { view_requested_document: [1, 2, 3, 4], view_requested_document_restricted: [1, 2] },
          expected_query: "((catalog_requested_documents.user_id = '1002' AND catalog_requested_documents.workspace_id IN ('1','2','3','4')) OR ((catalog_requested_documents.workspace_id in ('1','2','3','4'))) AND ((catalog_requested_documents.workspace_id IN ('1','2')) OR (catalog_requested_documents.workspace_id IN ('1','2','3','4') AND (catalog_requested_documents.restricted = FALSE))))"
        )
      end

      it 'handles nil privileged_workspace_from_cache values' do
        test_query_build(
          user_id: 1003,
          scopes: { all: { ws: [1, 2] } },
          privileged_cache: { view_requested_document: nil, view_requested_document_restricted: nil },
          expected_query: "(catalog_requested_documents.workspace_id in ('1','2'))"
        )
      end

      it 'handles empty workspace arrays' do
        test_query_build(
          user_id: 1004,
          scopes: {},
          privileged_cache: { view_requested_document: [], view_requested_document_restricted: [] },
          expected_query: '1 = 0'
        )
      end

      it 'handles empty cache hash' do
        test_query_build(
          user_id: 1005,
          scopes: { all: { ws: [1, 2] } },
          privileged_cache: {},
          expected_query: "(catalog_requested_documents.workspace_id in ('1','2'))"
        )
      end

      it 'returns requester-only query when scopes empty and all workspaces are restricted' do
        test_query_build(
          user_id: 1012,
          scopes: {},
          privileged_cache: { view_requested_document: [1, 2], view_requested_document_restricted: [1, 2] },
          expected_query: "(catalog_requested_documents.user_id = '1012' AND catalog_requested_documents.workspace_id IN ('1','2'))"
        )
      end

      it 'returns restricted condition when scopes empty but cache has workspaces' do
        test_query_build(
          user_id: 1006,
          scopes: {},
          privileged_cache: { view_requested_document: [1, 2], view_requested_document_restricted: [] },
          expected_query: "((catalog_requested_documents.user_id = '1006' AND catalog_requested_documents.workspace_id IN ('1','2')) OR (catalog_requested_documents.workspace_id IN ('1','2') AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'returns OR condition when scopes empty but cache has partial restricted workspaces' do
        test_query_build(
          user_id: 1007,
          scopes: {},
          privileged_cache: { view_requested_document: [1, 2, 3], view_requested_document_restricted: [1] },
          expected_query: "((catalog_requested_documents.user_id = '1007' AND catalog_requested_documents.workspace_id IN ('1','2','3')) OR ((catalog_requested_documents.workspace_id IN ('1')) OR (catalog_requested_documents.workspace_id IN ('1','2','3') AND (catalog_requested_documents.restricted = FALSE))))"
        )
      end

      it 'handles restricted_ws as superset of ws' do
        test_query_build(
          user_id: 1008,
          scopes: { all: { ws: [1] } },
          privileged_cache: { view_requested_document: [1], view_requested_document_restricted: [1, 2] },
          expected_query: "((catalog_requested_documents.user_id = '1008' AND catalog_requested_documents.workspace_id IN ('1')) OR ((catalog_requested_documents.workspace_id in ('1'))) AND ((catalog_requested_documents.workspace_id IN ('1','2')) OR (catalog_requested_documents.workspace_id IN ('1') AND (catalog_requested_documents.restricted = FALSE))))"
        )
      end

      it 'handles restricted_ws completely disjoint from ws' do
        test_query_build(
          user_id: 1009,
          scopes: { all: { ws: [1, 2] } },
          privileged_cache: { view_requested_document: [1, 2], view_requested_document_restricted: [3, 4] },
          expected_query: "((catalog_requested_documents.user_id = '1009' AND catalog_requested_documents.workspace_id IN ('1','2')) OR ((catalog_requested_documents.workspace_id in ('1','2'))) AND ((catalog_requested_documents.workspace_id IN ('3','4')) OR (catalog_requested_documents.workspace_id IN ('1','2') AND (catalog_requested_documents.restricted = FALSE))))"
        )
      end

      it 'handles ws empty but restricted_ws present' do
        test_query_build(
          user_id: 1010,
          scopes: {},
          privileged_cache: { view_requested_document: [], view_requested_document_restricted: [1] },
          expected_query: "((catalog_requested_documents.workspace_id IN ('1')) OR (catalog_requested_documents.workspace_id IN (NULL) AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end

      it 'handles ws absent from cache but restricted_ws present' do
        test_query_build(
          user_id: 1011,
          scopes: {},
          privileged_cache: { view_requested_document_restricted: [1, 2] },
          expected_query: "((catalog_requested_documents.workspace_id IN ('1','2')) OR (catalog_requested_documents.workspace_id IN (NULL) AND (catalog_requested_documents.restricted = FALSE)))"
        )
      end
    end

    context 'different privileges' do
      it 'handles delete_requested_document privilege' do
        user = instance_double(User, id: 123)
        allow(user).to receive(:privileged_workspaces_groups_by_scope)
          .with('requested_document', :delete_requested_document)
          .and_return({ all: { ws: [1, 2] } })
        allow(user).to receive(:privileged_workspace_from_cache)
          .and_return({ delete_requested_document: [1, 2], delete_requested_document_restricted: [] })

        result = described_class.build(user, :delete_requested_document)
        expect(result).to include('catalog_requested_documents.workspace_id in (\'1\',\'2\')')
        expect(result).to include('catalog_requested_documents.restricted = FALSE')
      end

      it 'handles generate_requested_document privilege' do
        user = instance_double(User, id: 456)
        allow(user).to receive(:privileged_workspaces_groups_by_scope)
          .with('requested_document', :generate_requested_document)
          .and_return({ assigned: { ws: [3, 4] } })
        allow(user).to receive(:privileged_workspace_from_cache)
          .and_return({ generate_requested_document: [3, 4], generate_requested_document_restricted: [3] })

        result = described_class.build(user, :generate_requested_document)
        expect(result).to include('catalog_requested_documents.owner_id = \'456\'')
        expect(result).to include('catalog_requested_documents.workspace_id IN (\'3\')')
      end
    end
  end
end
