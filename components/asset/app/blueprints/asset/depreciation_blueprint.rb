# frozen_string_literal: true
module Asset
  class DepreciationBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :name, :description, :depreciation_type, :months
      field :depreciation_type_name do |obj|
        Cmdb::CmdbHelper::DEPRECIATION_TYPE_OPTIONS_BY_VALUE[obj.depreciation_type].titleize
      end
    end

    view :config_export do
      fields :name, :description, :depreciation_type, :months
    end
  end
end
