# frozen_string_literal: true
class Catalog::ItemBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :name, :delivery_time, :cost, :display_id, :category_id, :product_id, :quantity, :deleted, :icon_name, :group_visibility, :agent_group_visibility, :attachment_visibility, :package, :item_type, :ci_type_id, :visibility, :workspace_id
  end

  view :central_heavy_fields do
    fields :description, :short_description, :cost, :quantity, :deleted, :group_visibility, :agent_group_visibility,
           :attachment_visibility, :package, :visibility, :icon_name, :product_id, :category_id, :name, :delivery_time,
           :item_type, :ci_type_id, :delivery_time_visibility, :group_visibilities_group_id,
           :agent_group_visibilities_group_id, :workspace_id, :updated_at, :cost_visibility, :quantity_visibility, :template_id, *Catalog::ItemConstants::ITAM_FULFILL_CONFIG_ATTRIBUTES
    field :desc_un_html do |item|
      Helpdesk::HtmlSanitizer.plain(item.description)
    end
    fields :agent_workspace_visibilities_workspace_id, :group_visibilities_item_id
    field :applicable_to_workspace_ids, account_mode: :msp
  end

  view :central_skeleton do
    fields :cost_visibility, :quantity_visibility, :delivery_time_visibility, :group_visibilities_group_id, :agent_group_visibilities_group_id
  end

  view :public_api_index do
    include_view :skeleton
    excludes :attachment_visibility , :package, :cost
    fields  :cost_visibility, :delivery_time_visibility, :visibility
    field :applicable_to_workspace_ids, account_mode: :msp
    field :attachment_visibility, name: :allow_attachments
    field :quantity_visibility, name: :allow_quantity
    field :cost_for_portal, name: :cost
    field :package, name: :is_bundle, default: false
    field :create_child, default: false
    field :configs do |obj|
      obj.configs&.except('requested_for', 'doc_field_mapping', 'placeholder_mappings', 'template_field_mappings')
    end
  end

  view :public_api do
    include_view :public_api_index
    field :agent_group_visibilities do |obj|
      { group_id: obj.agent_group_visibilities.map(&:group_id) }
    end
    field :agent_workspace_visibilities do |obj|
      { workspace_ids: obj.agent_workspace_visibilities.map(&:group_id) }
    end
    field :cost_for_portal, name: :cost
    field :custom_field_as_json_v2, name: :custom_fields
    field :child_items do |obj|
      obj.fetch_additional_items(User.current, false)
    end
    fields :icon_url
    excludes :attachment_visibility , :package
  end

  view :private_api_index do
    include_view :translated_view
    include_view :public_api_index
    field :icon_detail
    field :cost_for_portal, name: :cost
    excludes :description
  end

  view :private_api_show do
    include_view :translated_view
    include_view :public_api
    excludes :child_items
    field :requested_for_map_attr, if: -> (_obj, _options) { Account.current.api_requested_for_lookup? } do |item|
      item.requested_for.dig('api_config', 'fs_map_attr')
    end
    field :custom_fields do |item, options|
      item.custom_field_as_json_ember({ translate: options[:translate] })
    end
    fields :icon_detail, :attachment_mandatory, :category_name
    field :applicable_to_workspace_ids, account_mode: :msp
    field :loaned_item_locations, name: :locations, if: ->(item, _options) { item.loaned? && Account.current.ham_enabled? }
  end

  view :private_channel do
    include_view :public_api
    field :custom_fields do |item, _options|
      item.custom_field_as_json_v2({ requester: false, include_nested_choice_objs: true })
    end
  end

  view :private_additional_items do
    include_view :translated_view
    include_view :skeleton
    excludes :attachment_visibility, :package, :short_description
    fields :cost_visibility, :icon_detail, :attachment_mandatory
    field :attachment_visibility, name: :allow_attachments
    field(:mandatory) { |item| !item.mandatory.zero? }
    field :quantity_visibility, name: :allow_quantity
    field :cost_for_portal, name: :cost
    field :custom_fields do |item, options|
      item.custom_field_as_json_ember({ translate: options[:translate] })
    end
  end

  view :central_associations do
    association :category, blueprint: Catalog::CategoryBlueprint, view: :associated_skeleton
    association :ci_type, blueprint: Asset::CiTypeBlueprint, view: :associated_skeleton
    association :workspace, blueprint: WorkspaceBlueprint, view: :workspace_association
  end

  view :channel_api do
    include_view :skeleton
    field :description_text, name: :description
    field :short_description
    field :service_form_id
    field :group_visibilities_group_id, name: :visible_group_ids
    field :agent_group_visibilities_group_id, name: :agent_visible_group_ids
  end

  view :channel_api_v2 do
    include_view :channel_api
    field :api_name
    field :icon_url
    field :custom_fields, if: ->(_item, options) { options[:includes]&.include?('custom_fields') } do |item, options|
      item.custom_field_as_json_v2({ requester: false, includes: options[:includes] }) || []
    end
  end

  view :channel_api_fields do
    include_view :channel_api_v2
    field :custom_fields do |item, _options|
      item.all_agent_fields
    end
  end

  view :support_search do
    include_view :translated_view
    field :display_id, name: :id
    field :id, name: :item_id
    fields :icon_url, :category_name
    excludes :description
  end

  view :channel_common do
    fields :name, :display_id, :currency_symbol
    field :cost_for_portal, name: :cost
  end

  view :channel_view do
    include_view :channel_common
    fields :short_description
    field :icon_url do |item|
      item.icon_url(expiry: 7.days.to_i)
    end
  end

  view :va_slack_suggested_items_view do
    include_view :channel_view
    field :catalog_item_url, name: :url
  end

  view :gchat_suggested_items_view do
    include_view :channel_view
    field :catalog_item_url, name: :url
  end

  view :support_base do
    include_view :translated_view
    fields :id, :display_id, :quantity_visibility, :icon_url
    field :cost_for_portal, name: :cost, if: -> (item, _options) { item.cost_visibility }
  end

  view :support_common do
    include_view :support_base
    field :delivery_time_for_portal, name: :delivery_time, if: -> (item, _options) { item.delivery_time_visibility }
    fields :attachment_visibility, :cc_enabled?, :cc_only_company?, :ci_type_id,
           :package, :loaned?, :attachment_mandatory
    field :requested_for
    association :category, blueprint: Catalog::CategoryBlueprint, view: :support
    Catalog::ItemConstants::ITAM_FULFILL_CONFIG_ATTRIBUTES.each do |attr|
      field attr, if: ->(_item, _options) { Account.current.itam_powered_from_device42? }
    end
  end

  view :support do
    include_view :support_common
    association :requester_fields, name: :fields, blueprint: Catalog::ItemFormFieldBlueprint,
                                   view: :support
  end

  view :support_v2 do
    include_view :support_common
    field :fields do |item, options|
      Catalog::ItemFormFieldBlueprint.render_as_json(item.requester_fields, { view: :support_v2, translate: options[:translate] })
    end
  end

  view :support_additional_items do
    include_view :support_base
    fields :attachment_mandatory, :attachment_visibility
    field(:mandatory) { |item| !item.mandatory.zero? }
  end

  view :support_index do
    include_view :translated_view
    field :display_id, name: :id
    fields :cost_for_portal, :icon_name,
           :icon_url, :delivery_time_for_portal, :category_id
    excludes :description
  end

  view :channel_info do
    include_view :channel_view
    field :delivery_time_for_portal, name: :delivery_time, if: -> (item, _options) { item.delivery_time_visibility }
    field :open_in_portal do |item, _|
      item.va_complex_form?
    end
  end

  view :channel_form do
    include_view :channel_common
    field :is_quantity_visible?, name: :quantity_visible
    field :form_data do |item, options|
      ServiceBot::Services::SrFormHandler.new(item, options[:params], options[:errors]).build
    end
  end

  view :service_bot do
    field :display_id, name: :id
    fields :name, :short_description, :icon_url
    field :cost, if: -> (_field_name, _item, _options ) { User.current.customer? ? _item.cost && _item.cost_visibility : _item.cost }
    field :delivery_time, if: -> (_field_name, _item, _options ) { User.current.customer? ? _item.delivery_time && _item.delivery_time_visibility : _item.delivery_time }
    field :quantity_visibility, if: -> (_field_name, _item, _options ) { _item.quantity_visibility }
    association :fields, blueprint: Catalog::ItemFormFieldBlueprint, view: :service_bot, if: ->(_field_name, _item, _options) { _options[:fields] } do |item|
      item.servicebot_fields
    end
  end

  view :catalog_item_filter do
    fields :id
    field :translated_name, name: :name
  end

  view :multiturn do
    fields :id, :name, :short_description
    field :multiturn_supported do |item, options|
      item.multiturn_supported?(workspace_id: options.dig(:params, :realm_workspace_id), channel_type: options.dig(:params, :channel_type))
    end
    association :fields, blueprint: Catalog::ItemFormFieldBlueprint, view: :service_bot do |item|
      item.mandatory_fields
    end
    field :catalog_item_url, name: :link
  end
  view :requested_item_private_api_index do
    include_view :associated_skeleton
    field :name do |item, options|
      options[:translate] ? item.translated_name : item.name
    end
    fields :cost_visibility, :quantity_visibility, :icon_detail, :attachment_mandatory
    Catalog::ItemConstants::ITAM_FULFILL_CONFIG_ATTRIBUTES.each do |attr|
      field attr, if: ->(_item, _options) { Account.current.itam_powered_from_device42? }
    end
    field :item_type_hash, name: :item_type
    association :application, blueprint: Software::ApplicationBlueprint, view: :associated_catalog_item, if: ->(_field_name, item, _options) { !Account.current.itam_powered_from_device42? && item.software? && item.application }
    association :ci_type, blueprint: Asset::CiTypeBlueprint, view: :associated_catalog_item, if: ->(_field_name, _user, _options) { !Account.current.itam_powered_from_device42? }
    association :product, blueprint: Cmdb::ProductBlueprint, view: :associated_catalog_item, if: ->(_field_name, _user, _options) { !Account.current.itam_powered_from_device42? }
    excludes :cost, :category_id, :product_id, :ci_type_id, :quantity, :icon_name, :delivery_time, :group_visibility, :agent_group_visibility, :package, :visibility, :attachment_visibility, :created_at, :updated_at
  end

  view :requested_item_private_api_show do
    field :short_description
    field :description
    include_view :requested_item_private_api_index
  end

  view :basic_info do
    fields :id, :name
  end

  view :workflow_evaluator_view do
    fields :quantity, :cost, :delivery_time, :name
  end

  view :workflow_evaluator_service_item_basic_view do
    fields :quantity, :cost, :delivery_time, :name
  end

  view :workflow_evaluator_id_name_view do
    fields :name
  end

  view :item_more_info do
    include_view :translated_view
    field :custom_fields do |item, options|
      item.custom_field_as_json_v2({ requester: false, api_v2: true, exclude_content_field: true, skip_choices: true, translate: options[:translate] })
    end
    excludes :name
  end

  view :item_fields do
    field :quantity_visibility
    field :custom_fields do |item|
      item.custom_field_as_json_v2({ requester: false, api_v2: true, include_formula_metadata: true })
    end
  end

  view :freddy_acl do
    fields :id
    field :name, name: :title
    field :description do |item|
      ActionView::Base.full_sanitizer.sanitize(item.description)
    end
    field :short_description
    field :catalog_item_url, name: :link
    field :multiturn_supported do |item, options|
      item.multiturn_supported?(workspace_id: options.dig(:params, :realm_workspace_id), channel_type: options.dig(:params, :channel_type))
    end
    association :fields, blueprint: Catalog::ItemFormFieldBlueprint, view: :freddy_acl do |item|
      item.mandatory_fields
    end
  end

  view :config_export do
    fields :name, :description, :short_description, :cost, :display_id, :cost_visibility, :quantity, :quantity_visibility, :delivery_time, :delivery_time_visibility, :visibility, :deleted,  :icon_name, :group_visibility, :attachment_visibility, :package, :create_child, :configs, :item_type, :agent_group_visibility
    field :applicable_to_workspace_ids, account_mode: :msp
    field :category_api_name do |item|
      item.category.api_name
    end
    field :document_api_name do |item|
      item.document_template.try(:api_name)
    end
    field :shared_field_api_names do |item|
      item.shared_fields.map(&:api_name)
    end
    field(:br_limit) { |obj| obj.business_rule_limit }
    association :fields, blueprint: Catalog::ItemFormFieldBlueprint, view: :config_export
    transform Catalog::ItemTransformer
    association :icon, blueprint: Helpdesk::AttachmentBlueprint, view: :export
  end

  view :config_dependencies do
    # direct belongs_to
    association :category, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :product, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :ci_type, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :document_template, blueprint: InstanceManagement::EntityDependencyBlueprint

    # direct has_many
    association :flat_fields, blueprint: Catalog::ItemFormFieldBlueprint, view: :config_dependencies
    association :requester_groups, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :agent_groups, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :agent_workspaces, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :additional_items, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :shared_fields, blueprint: InstanceManagement::EntityDependencyBlueprint

    field(:dependencies) do |obj|
      deps = []
      t = Catalog::ItemTransformer.new
      t.apply_config_dependency_transforms!(obj)
      t.dependency_hash[:dependencies] ||= []
      deps.concat(t.dependency_hash[:dependencies])
    end

    transform InstanceManagement::DependencyTransformer
  end

  view :minimal do
    fields :id, :display_id, :name
  end

  view :basic_fields do
    fields :id, :name, :display_id, :short_description, :cost_for_portal
    field(:botified) { |item| item.botified || false }
    fields :cost_visibility, :quantity_visibility, :attachment_visibility
    field(:cc_enabled?) { |item| item.cc_enabled? || false }
    fields :cc_only_company?, :attachment_mandatory
  end

  view :basic_with_icon do
    include_view :basic_fields

    field :icon_url
  end

  view :basic_with_custom do
    include_view :basic_fields

    field :requester_fields, name: :custom_fields
  end

  view :additional_item_basic do
    include_view :basic_with_icon

    fields :mandatory
  end

  view :full do
    include_view :basic_with_custom

    fields :description, :delivery_time_visibility, :ci_type_id, :package, :loaned?, :delivery_time_for_portal, :icon_url
  end

  view :search_autocomplete do
    field :id
    field :value do |item, options|
      options[:translate] ? item.translated_name : item.name
    end
  end

  view :translated_view do
    %i[name short_description description].each do |field_name|
      field field_name do |item, options|
        options[:translate] ? item.send("translated_#{field_name}") : item.send(field_name)
      end
    end
  end

  view :api_linked_service_items do
    fields :id, :display_id, :created_at, :updated_at, :name, :service_form_id, :category_id
    field :category_name, if: -> (_obj, _options) { _obj.category[:name] }
  end

  view :api_service_items do
    include_view :api_linked_service_items
    field :linked do |_obj, _options|
      (_options[:linked_form_ids] || []).include?(_obj.service_form_id)
    end
  end

  view :doc_template_linked_catalog_items do
    include_view :minimal
    fields :short_description, :visibility, :icon_url
    field :category_name
  end

  view :document_fulfillment_settings do
    fields :id

    field(:document_fulfillment_settings) do |item|
      get_document_fulfillment_settings(item)
    end
  end

  def self.get_document_fulfillment_settings(item)
    template = item.document_template
    return if template.blank?

    {
      restricted_document: template.restricted,
      esign_document: template.esign_template?,
      resolved_esign_app_id: template.resolved_esign_app_id
    }
  end
end
