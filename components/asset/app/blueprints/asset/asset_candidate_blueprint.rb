# frozen_string_literal: true
module Asset
  class AssetCandidateBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :source_id, :source_type, :discovered_asset_name, :asset_id, :deleted
    end

    view :central_heavy_fields do
      field :meta
    end

    view :private_api_index do
      include_view :skeleton
      include_view :central_heavy_fields
      field :workspace_id, if: ->(_obj, _options) { Account.current.multi_workspace_mode? }
    end

    view :private_api_show do
      include_view :private_api_index
    end
  end
end
