# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AssetDepreciationConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.cmdb_depreciations
      end

      def export(model)
        Asset::DepreciationBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(asset_depreciation, api_name, model_hash, import_options = {})
        asset_depreciation ||= scoper.new(api_name: api_name)
        asset_depreciation.assign_attributes(model_hash)
        asset_depreciation.save!
        import_result(:completed, asset_depreciation)
      end

      private

      def construct_hyperlink(model)
        "/cmdb/finance"
      end
      alias_method :fallback_url, :construct_hyperlink
    end
  end
end
