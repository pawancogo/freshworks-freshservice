# frozen_string_literal: true
module Search
  module Association
    module Asset
      class << self
        MODEL_CHANGES_ES_ASSOCIATION_ATTRIBUTES = %i(name ci_type_id agent_id group_id)

        def update_association?(asset)
          asset.model_changes && MODEL_CHANGES_ES_ASSOCIATION_ATTRIBUTES.any? { |prop| asset.model_changes.key?(prop) }
        end

        def fetch_custom_write_params(asset)
          {
            conditions: {
              tickets: ::Ticket::Search::WriteHelper.asset_write_conditions(asset.id, asset.model_changes),
              itil_changes: ::Change::Search::WriteHelper.asset_write_conditions(asset.id, asset.model_changes),
              releases: ::Release::Search::WriteHelper.asset_write_conditions(asset.id, asset.model_changes)
            },
            value: asset.id,
            joins: {
              tickets: ::Ticket::Search::WriteHelper.asset_write_joins,
              itil_changes: ::Change::Search::WriteHelper.asset_write_joins,
              releases: ::Release::Search::WriteHelper.asset_write_joins
            }
          } # Using manual join due to default scope in cmdb_requests
        end
      end
    end
  end
end
