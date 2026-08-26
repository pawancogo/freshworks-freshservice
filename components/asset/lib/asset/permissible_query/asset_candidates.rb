# frozen_string_literal: true
module Asset
  module PermissibleQuery
    class AssetCandidates < Workspace::PermissibleQuery::Assets
      private

      def account_condition(ws_ids)
        query = '(asset_candidates.workspace_id in (?))'
        [query, ws_ids]
      end

      # Constructing the same query as account_condition as there's no group association with asset_candidates
      def group_condition(ws_ids, _gp_ids)
        account_condition(ws_ids)
      end

      # Constructing the same query as account_condition as there's no agent association with asset_candidates
      def assigned_condition(ws_ids)
        account_condition(ws_ids)
      end
    end
  end
end
