# frozen_string_literal: true
class Software::ApplicationBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    field :name
    field :status_hash, name: :status
    field :application_type_hash, name: :application_type
    fields :source_id, :source_value
  end

  view :skeleton do
    fields :category_id, :user_id, :directory_ref_id, :deleted, :created_by, :manufacturer_id, :correlation_id
  end

  view :polymorphic_associated_skeleton do
    fields :user_id, :manufacturer_id, :created_by, :deleted, :directory_ref_id
    field :source_names, name: :sources
    field :category_name, name: :category
  end

  view :central_skeleton do
    fields :config_id, :transaction_id, :instance_identifier, :trace_id, :workspace_id, :is_hagrid_enabled
  end

  view :central_heavy_fields do
    fields :potential_saving_cost, :installation_count, :contracts_count
    field :user_count, name: :users_count
    field :custom_field_hash_v2, name: :custom_fields
    field :additional_data do |application|
      application.additional_data.except(:overview, :graph_data, :last_sync_date)
    end
  end

  view :central_associations do
    association :application_category, blueprint: Software::ApplicationCategoryBlueprint, view: :associated_skeleton, name: :category
    association :manufacturer, blueprint: Software::ManufacturerBlueprint, view: :associated_skeleton
    association :manager, blueprint: UserBlueprint, view: :associated_skeleton, name: :managed_by
  end

  view :count_stats do
    field :user_count
    field :installation_count
  end

  view :usage do
    field :additional_data do |application|
      {
        overview: application.overview,
        graph_data: application.graph_data,
        last_sync_date: application.last_sync_date
      }
    end
  end

  view :public_api_index do
    fields :id, :name, :description, :notes, :publisher_id, :created_at, :updated_at, :workspace_id
    field :minimum_usage_threshold, if:-> (_obj, _options) { feature?(FeatureConstants::CMDB) && features_any?(FeatureConstants::SAAS_MANAGEMENT) }
    field :insights_enabled, if:-> (_obj, _options) { feature?(FeatureConstants::CMDB) && features_any?(FeatureConstants::SAAS_MANAGEMENT) }
    field :application_type do |application|
      Cmdb::Application::APP_TYPES[application.application_type]
    end
    field :status do |application|
      (Cmdb::Application::STATUS_CODES[application.status_id] || :discovered).to_s.humanize(capitalize: false)
    end
    field :user_id, name: :managed_by_id
    field :category_name, name: :category
    field :source_names, name: :sources
    field :device42_id, if: ->(_obj, _options) { RequestStore.read(:channel_api) }
    field :author_type, if: ->(_obj, _options) { RequestStore.read(:channel_api) }
    include_view :count_stats
    include_view :usage
  end

  view :public_api_show do
    include_view :public_api_index
  end

  view :private_api_index do
    include_view :public_api_index
    field :status_id do |application|
      application.status_id || Cmdb::Application::STATUS_KEYS_BY_LABELS[:discovered]
    end
    # to avoid logo fetch in front-end, for now checking feature flag
    field :directory_ref_id, if:-> (_obj, _options) { feature?(FeatureConstants::CMDB) && features_any?(FeatureConstants::SAAS_MANAGEMENT) }
    field :instance_identifier, if:-> (_obj, _options) { feature?(FeatureConstants::CMDB) && features_any?(FeatureConstants::SAAS_MANAGEMENT) }
    field :get_manager_info, name: :managed_by
    field :contract_value
    field :allow_status_change
    association :manufacturer, blueprint: Software::ManufacturerBlueprint, view: :associated_skeleton
    excludes :notes
    excludes :additional_data
  end

  view :private_api_show do
    include_view :public_api_index
    field :custom_field do |application|
      application.custom_field.compact
    end
    field :license_count do |_application, args|
      args[:app_license_count].presence || 0
    end
    field :directory_ref_id, if:-> (_obj, _options) { feature?(FeatureConstants::CMDB) && features_any?(FeatureConstants::SAAS_MANAGEMENT) }
    field :instance_identifier, if:-> (_obj, _options) { feature?(FeatureConstants::CMDB) && features_any?(FeatureConstants::SAAS_MANAGEMENT) }
    field :get_manager_data, name: :managed_by
    field :integration_name, name: :direct_integration_name
    field :allow_status_change
    association :manufacturer, blueprint: Software::ManufacturerBlueprint, view: :associated_skeleton
  end

  view :associated_asset_item do
    fields :id, :name
    field :application_type_hash, name: :application_type
  end

  view :installed_application do
    fields :id, :name, :manufacturer_id, :status_id, :category_id, :created_at, :updated_at
  end

  view :associated_catalog_item do
    fields :id, :name
    field :status_hash, name: :status
  end

  view :support_v2 do
    fields :id
    field :name do |application_user|
      application_user.application.name
    end
    field :managed_by do |application_user|
      application_user.application.manager&.name
    end
  end
end
