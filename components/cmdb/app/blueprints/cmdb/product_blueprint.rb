# frozen_string_literal: true
class Cmdb::ProductBlueprint < ApplicationBlueprint
  # To be used for pushing central specific payload
  view :skeleton do
    fields :name, :ci_type_id
  end

  view :central_skeleton do
    fields :status, :acq_mode, :depreciation_id, :category_id, :manufacturer
  end

  view :public_api do
    exclude :ci_type_id
    field :manufacturer
    field :ci_type_id, name: :asset_type_id
    field :description_html, name: :description
    field :description, name: :description_text
    field :depreciation_id, name: :depreciation_type_id
    field :status do |obj|
      Itil::Product::STATUS_NAMES_BY_KEY[obj.status]
    end
    field :acq_mode, name: :mode_of_procurement do |obj|
      Itil::Product::MODE_NAMES_BY_KEY[obj.acq_mode]
    end
    association :vendors, blueprint: Cmdb::VendorBlueprint, view: :public_api_show, if: -> (_field_name, _obj, options) {
      options.include?(:vendors)
    } do |_obj, options|
      options[:vendors]
    end
  end

  view :central_heavy_fields do
    field :description_html, name: :description
    field :description, name: :description_text
  end

  view :associated_catalog_item do
    fields :id, :name
  end

  view :list do
    fields :id, :name
  end

  view :config_export do
    fields :name, :manufacturer, :status, :acq_mode, :description_html

    field :depreciation_api_name do |obj|
      obj.depreciation&.api_name
    end

    field :ci_type_api_name do |obj|
      obj.ci_type.api_name
    end

    association :product_vendors, blueprint: Cmdb::ProductVendorBlueprint, view: :config_export
  end

  view :config_dependencies do
    association :depreciation, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :ci_type, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :vendors, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end
end
