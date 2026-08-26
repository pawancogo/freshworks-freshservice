class Asset::ConfigItemBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :display_id, :name
    field :impact do |obj|
      {id: obj.impact, name: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[obj.impact]}
    end
    field :end_of_life
  end

  view :central_skeleton do
    field :health_cycle, unless: -> (item, _options) { item.health_status_cycle_uuid.blank? } do |item|
      {
        uuid: item.health_status_cycle_uuid,
        downtime: item.previous_health_downtime,
        uptime: item.health_up_time
      }
    end
    field :health
    field :workspace_id
    # This is added as this info is needed in analytics to
    # execute few rules for data destruction
    field :roots_ref_id
  end

  view :private_installed_asset do
    field :display_id, name: :id
    fields :name, :ci_type_id, :impact, :user_id, :department_id, :agent_id, :group_id, :location_id, :usage_type
  end

  view :ticket_associated_config_items do
    include_view :private_installed_asset
    excludes :id, :group_id, :location_id, :usage_type
    fields :description, :assigned_on, :author_id, :author_type, :deleted, :display_id, :salvage
    field :created_at, name: :created
    field :updated_at, name: :updated
    transform Asset::CmdbRequestTransformer
  end

  view :pcr_public_api_show do
    fields :name, :display_id, :impact, :description, :agent_id, :asset_tag, :group_id, :department_id
  end

  view :central_heavy_fields do
    fields :roots_ref_id, :deleted, :disabled, :trashed, :expiry_notified, :alias_name, :human_display_id,
           :depreciation_id, :depreciation_type, :salvage, :asset_tag, :wf_event_id, :department_id, :agent_id,
           :group_id, :user_id, :author_id, :author_type, :location_id, :description, :ci_type_id,
           :product_name, :domain_name, :vendor_name, :state_name, :aws_account_name, :aws_region_name, :assigned_on,
           :updated_at, :end_of_life, :last_updated_source, :last_updated_source_id, :name, :workspace_id, :device42_id
    field :plain_description do |obj|
      Helpdesk::HtmlSanitizer.plain(obj.description)
    end
    field :impact do |obj|
      { id: obj.impact, name: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[obj.impact] }
    end
    field :usage_type do |obj|
      {id: obj.usage_type, name: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY[obj.usage_type]}
    end
    field :level_fields_and_values, name: :type_fields
    fields :associated_problems_count, :associated_changes_count, :associated_releases_count, :associated_tickets_count
    field :expense_details
    field :product_acquisition_mode
    field :ci_level_fields
    fields :product_id, :vendor_id, :mac_addresses, :serial_number, :installed_machine_name,
           :operating_system, :location_name, :ci_type_name, :department_name, :used_by, :used_by_email,
           :managed_by_email, :agent_name, :group_name, :uuid, :item_id, :ip_addresses, :imei_number
    field :scan_agent_attr, name: :scan_agent
  end

  view :central_associations do
    association :user, blueprint: UserBlueprint, view: :associated_skeleton
    association :agent, blueprint: UserBlueprint, view: :associated_skeleton
    association :ci_type, blueprint: Asset::CiTypeBlueprint, view: :associated_skeleton
  end

  view :support do
    fields :id, :name, :asset_tag
    field(:asset_type) { | item| item.ci_type.label }
  end

  view :support_v2 do
    fields :id, :name
    field :managed_by do |config_item|
      config_item.agent&.name
    end
  end

  view :mobile_ticket_details do
    fields :display_id, :name
    fields :human_display_id, :used_by, :ci_type_name
  end

  view :associated_config_item do
    fields :id, :name, :display_id, :agent_id, :user_id, :created_at, :updated_at, :source_asset_ids
    field(:department_name) { |item| item.department_id ? item.department.name : nil }
    field(:location_name) { |item| item.location_id ? item.location.name : nil }
    field(:impact) { |item| { id: item.impact, name: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[item.impact] } }
    field(:asset_type) { |item| item.ci_type.label }
    field(:user_name) { |item| item.user_id ? item.user.name : nil }
    field(:is_hardware) { |item| item.hardware? }
    field(:host_name) { |item| (item.is_active? && item.hardware? && item.is_computer? && item.hostname.present?) ? item.hostname : nil }
    field :asset_permission, if: -> (_obj, _options) { User.current.present? } do |obj, _options|
      User.current.has_asset_permission?(obj)
    end
    ## Check if its cloud asset, belongs to cloud discovery asset types, has take action feature enabled and is authored by cloud discovery
    include_view :private_cloud_action_supported
  end

  view :impacted_services do
    fields :id, :name, :impact, :display_id, :agent_id, :group_id, :created_at, :updated_at
    # agent_name and group_name can be removed from response once tickets and changes are on ember
    fields :agent_name, :group_name
    field :workspace_id, if: ->(_obj, _options) { Account.current.multi_workspace_mode? }
    field(:type_fields) do |item|
      {
        "health_#{Cmdb::CiType.services.id}": Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY[item.health]&.titleize
      }
    end
    field(:location_name) { |item| item.location_id ? item.location.name : nil }
  end

  view :reader_result_view do
    fields :display_id, :name, :asset_tag, :ci_type_id, :impact, :description, :location_id, :department_id, :agent_id, :user_id, :group_id, :end_of_life
    field :impact_value do |obj|
      Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[obj.impact]
    end
    field :ci_type_id_value do |obj|
      obj.ci_type&.name
    end
    field :department_id_value do |obj|
      obj.department&.name
    end
    field :agent_id_value do |obj|
      obj.agent&.name
    end
    field :managed_by_email do |obj|
      obj.agent&.email
    end
    field :group_id_value do |obj|
      obj.group&.name
    end
    field :user_id_value do |obj|
      obj.user&.name
    end
    field :used_by_email do |obj|
      obj.user&.email
    end
    field :location_id_value do |obj|
      obj.location&.name
    end
    field :levelfield_values, name: :custom_fields
  end

  view :reader_result_with_source_account_id_view do
    include_view :reader_result_view
    field :get_source_account_id, name: :source_account_id
  end

  view :issues do
    field :issues do |obj|
      {
          tickets_count: obj.unresolved_tickets_count,
          problems_count: obj.unresolved_problems_count,
          changes_count: obj.unresolved_changes_count,
          releases_count: obj.unresolved_releases_count
      }
    end
  end

  view :search do
    fields :id, :display_id, :name
  end

  view :fetch_assets do
    field :display_id, name: :id
    fields :name, :asset_tag, :quantity, :agent_id, :impact, :created_at, :updated_at
    field :user, if: ->(_obj, options) { options[:user_needed] != true } do |obj|
      {id: obj.user&.id, name: obj.user&.name}
    end
    field :location do |obj|
      {id: obj.location&.id, name: obj.location&.name}
    end
    field :department do |obj|
      {id: obj.department&.id, name: obj.department&.name}
    end
  end

  view :private_api_template_show do
    include_view :fetch_assets
    excludes :quantity, :location, :department
  end

  view :public_api_associated_assets do
    fields :id, :display_id, :name, :description
    field :ci_type_id, name: :asset_type_id
    field :impact do |config_item|
      Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[config_item.impact]
    end
    field :usage_type do |config_item|
      Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY[config_item.usage_type]
    end
    fields :asset_tag, :user_id, :department_id, :location_id, :agent_id, :group_id, :assigned_on, :created_at, :updated_at
  end

  view :private_api_associated_assets do
    include_view :associated_skeleton
    association :user, blueprint: UserBlueprint, view: :summary
  end

  view :private_api_index do
    field :type_fields, if: ->(_name, _obj, opt) { opt[:type_fields] } do |asset, opt|
      asset.level_field_values(opt[:level_fields_mapping][asset.ci_type_id]).tap do |obj|
        # added check to populte health field only for assets of service and sub types
        obj["health_#{Cmdb::CiType.services.id}"] = Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY[obj["health_#{Cmdb::CiType.services.id}"]]&.titleize if asset.roots_ref_id == Cmdb::CmdbConstants::CI_TYPES[:services]
      end
    end
    transform Asset::AssetRootFieldsTransformer
  end

  view :public_api_index do
    field :type_fields, if: ->(_name, _obj, options) { options[:type_fields] } do |obj, options|
      obj.level_field_values_public_api(options[:level_fields_mapping], options[:asset_states], options[:domain_names] || {}, options[:hardware_id], options[:association])
    end
    field :source_asset_ids, if: ->(_name, _obj, options) { options[:source_asset_ids] } do |obj, _options|
      obj.source_asset_ids
    end
    transform Asset::AssetRootFieldsTransformer do |_obj, options|
      Asset::AssetRootFieldsTransformer.new({association: options[:association]})
    end
  end

  view :private_attachments do
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
  end

  view :public_attachments do
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :public_api
  end

  view :public_api_show do
    include_view :public_api_index
    transform Asset::AssetRootFieldsTransformer
    include_view :public_attachments
  end

  view :private_api_show do
    include_view :public_api_index
    transform Asset::AssetRootFieldsTransformer do |_obj, options|
      Asset::AssetRootFieldsTransformer.new({association: options[:association]})
    end
    include_view :private_attachments
  end

  view :channel_api_workflow_service do
    fields :id, :display_id, :name, :description, :ci_type_id, :trashed, :disabled, :deleted, :created_at, :updated_at
  end

  view :private_cloud_action_supported do
    field(:is_cloud_action_supported ) { |item| item.cloud? && Cmdb::CmdbConstants::TAKE_ACTION_SUPPORTED_CI_TYPES.include?(item.ci_type.ref_id) && Cmdb::CmdbHelper::SOURCE_ID_MAPPING_KEYS.include?(item.author_type) && Account.current.itam_deprecated_cloud_actions? }
  end

  view :private_api_services_index do
    include_view :private_api_index
    transform Asset::AssetRootFieldsTransformer # Since transformers can't be included in views
    field :department_name
    field :user_name
  end

  view :private_api_services_show do
    field :deleted
    include_view :private_api_services_index
    transform Asset::AssetRootFieldsTransformer
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
  end

  view :impacted_services_result do
    field :id, name: :asset_id
    field :display_id, name: :display_id
    field :name, name: :display_name
    field :ci_type_name, name: :asset_type_name
    field :ci_type_id, name: :asset_type_id
    field :asset_type_ref_id do |obj, _opt|
      obj.ci_type.ref_id
    end
    field :asset_permission, if: -> (_obj, _options) { User.current.present? } do |obj, _options|
      User.current.has_asset_permission?(obj)
    end
    field :level_from_root do |_obj, options|
      options[:level]
    end
  end

  view :private_api_cloud_index do
    include_view :private_api_index
    transform Asset::AssetRootFieldsTransformer
    fields :ci_type_name, :location_name, :used_by, :department_name, :agent_name, :group_name
    include_view :private_cloud_action_supported
  end

  view :config_export do
    fields :name, :asset_tag, :impact, :description, :end_of_life, :assigned_on, :usage_type, :salvage

    field :ci_type_api_name do |obj|
      obj.ci_type.api_name
    end

    field :location_api_name do |obj|
      obj.location&.api_name
    end

    field :department_api_name do |obj|
      obj.department&.api_name
    end

    field :user_api_name do |obj|
      obj.user&.api_name
    end

    field :group_api_name do |obj|
      obj.group&.api_name
    end

    field :agent_api_name do |obj|
      obj.agent&.api_name
    end

    field :depreciation_api_name do |obj|
      obj.depreciation&.api_name
    end

    field :ci_type_ancestors do |obj|
      obj.ci_type.ancestors.map(&:api_name)
    end

    transform Asset::ConfigItemTransformer
  end

  view :config_dependencies do
    association :ci_type, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :location, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :department, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :user, blueprint: InstanceManagement::EntityDependencyBlueprint do |asset, _options|
      asset.user&.im_dependency_root
    end
    association :group, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :agent, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :depreciation, blueprint: InstanceManagement::EntityDependencyBlueprint
    field :dependencies do |asset, _options|
      Asset::ConfigItemTransformer.new.transform_dependency(asset.attributes.with_indifferent_access, asset)
    end
    transform InstanceManagement::DependencyTransformer
  end

  view :cloud_catalog_item do
    fields :catalog_items, :ci_type_id
  end

  view :ticket_associated_impacted_services do
    fields :ci_type_id, :impact, :deleted, :description, :name, :agent_id, :user_id, :group_id, :display_id
    field :created_at, name: :created
    field :updated_at, name: :updated
    field :health do |item|
      Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY[item.health]&.titleize
    end
  end

  view :workflow_evaluator_id_name_view do
    fields :id, :name
  end

  view :workflow_evaluator_asset_basic_view do
    field :display_id, name: :id
    fields :name, :ci_type_id, :impact, :user_id, :department_id, :agent_id, :group_id, :location_id, :usage_type
  end

  view :workflow_evaluator_view do
    # Include all basic attributes
    fields :id, :name, :display_id, :asset_tag, :description, :ci_type_id, :impact, :user_id, :department_id,
           :agent_id, :group_id, :location_id, :usage_type, :assigned_on, :created_at, :updated_at, :end_of_life,
           :salvage, :deleted, :disabled, :trashed, :expiry_notified, :alias_name, :human_display_id,
           :depreciation_id, :depreciation_type, :wf_event_id, :author_id, :author_type, :workspace_id,
           :product_name, :domain_name, :vendor_name, :state_name, :aws_account_name, :aws_region_name,
           :last_updated_source, :last_updated_source_id, :device42_id, :roots_ref_id

    # Use transformer for asset-specific computations
    transform Asset::AssetWorkflowEvaluatorTransformer
  end
end
