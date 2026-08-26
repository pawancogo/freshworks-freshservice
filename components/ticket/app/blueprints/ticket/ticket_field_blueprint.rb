# frozen_string_literal: true

class Ticket::TicketFieldBlueprint < ApplicationBlueprint
  extend ::Support::BlueprintHelpers::TicketField
  extend ::Itil::BlueprintHelpers::LookupField

  view :skeleton do
    field :central_v2_name, name: :name
    fields :label, :description, :state, :field_type, :position, :required,
           :required_for_closure, :field_options, :level, :column_name, :choices, :deleted,
           :default, :workspace_id
  end

  view :central_heavy_fields do
    fields :state, :required, :required_for_closure, :field_options, :deleted, :updated_at, :label,
           :description, :position
    field :picklist_values_by_display_id, name: :choices
  end

  # Overriding default behaviour in order to send column_name for Multi-select Fields.
  view :central_skeleton do
    field :column_name do |field|
      field.field_column_name
    end
    field :get_resource_field_name, name: :resourceFieldName, if: ->(_field_name, field, _options) { field.all_lookup_field? }
    field(:association, if: ->(_field_name, field, _options) { field.all_lookup_field? }) { |field| association_hash(field, 'helpdesk_ticket') }
    include_view :skeleton
  end

  view :public_api_v2 do
    fields :id, :label, :description, :field_type, :created_at, :updated_at, :position, :required_for_closure, :workspace_id
    field :name do |obj|
      obj.field_display_name
    end
    field :is_default_field?, name: :default_field
    field :required, name: :required_for_agents
    field :editable_in_portal, name: :customers_can_edit
    field :label_in_portal, name: :label_for_customers
    field :required_in_portal, name: :required_for_customers
    field :visible_in_portal, name: :displayed_to_customers
    field :section_field?, name: :belongs_to_section
    field :portal_cc, if: ->(_field_name, obj, _options) { !obj.field_options.nil? && obj.name == 'requester' } do |obj|
      obj.field_options&.dig('portalcc')
    end
    field :portalcc_to, if: ->(_field_name, obj, _options) { !obj.field_options.nil? && obj.name == 'requester' } do |obj|
      obj.field_options&.dig('portalcc_to')
    end
    field :date_only, if: ->(_field_name, obj, _options) { obj.field_type.eql?('custom_date') } do |obj|
      obj.date_only?
    end
    field :choices do |obj|
      Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(obj.field_type) ? obj.api_nested_choice_values : obj.api_choices(workspace: Workspace.current)
    end
    association :nested_fields, blueprint: ::Ticket::NestedTicketFieldBlueprint, default: [], view: :public_api_index do |field|
      field.nested_ticket_fields if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    end
    association :sections, blueprint: ::Ticket::SectionBlueprint, view: :skeleton do |obj, _options|
      obj.has_section? ? obj.sections : []
    end
  end

  view :private_api_v2 do
    include_view :public_api_v2
    field :label, extractor: FieldLabelExtractor, i18n_path: 'ticket_fields.form_fields'
    # temp hack to support legacy behavior on export
    # ideally, we should get only field details from the FE and render the labels in the worker itself
    field :label, name: :export_label, extractor: FieldLabelExtractor, i18n_path: 'ticket_fields.form_fields', skip_custom_field_translation: true
    field :choices, extractor: TicketFieldChoiceExtractor
    association :nested_fields, blueprint: ::Ticket::NestedTicketFieldBlueprint, default: [], view: :private_api_index do |field|
      field.nested_ticket_fields if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    end
    field :content do |field|
      field.field_options['content_details'] if field.content_field?
    end
    field :displayed_to_agents, default: true do |field|
      field.field_options['visible_to_agents'] if (field.content_field? || field.source_field?) && field.field_options
    end
    field :lookup_config do |field, options|
      next unless field.all_lookup_field?
      lookup_config(field, options)
    end
    field(:field_type) { |field| field_type(field) }
    field :field_options, if: -> (_field_name, obj, _options) { obj.field_type.eql?('custom_paragraph') } do |field|
      { mini_para_field: field.mini_para_field? }
    end
    field :deleted
  end

  # can be cleaned up with deprecation of components/ticket/app/controllers/ticket/ticket_fields_controller.rb
  view :public_api_ticket_fields do
    include_view :public_api_v2
    excludes :default_field, :portalcc_to, :active, :required, :field_options, :level, :deleted, :field_type, :belongs_to_section, :column_name, :nested_fields, :sections, :date_only, :workspace_id
    field :is_default_field?, name: :default
    field :field_type, name: :type
    field :portal_cc_to, if: ->(_field_name, obj, _options) { !obj.field_options.nil? && obj.name == 'requester' } do |obj|
      obj.field_options&.dig('portalcc_to')
    end
    field :choices, extractor: ApiTicketFieldChoiceExtractor, if: -> (_field_name, obj, _options) { ApiTicketFieldChoiceExtractor::API_TICKET_FIELDS.include?(obj.field_type) }
    association :nested_ticket_fields, blueprint: Ticket::NestedTicketFieldBlueprint, default: [], view: :public_api_ticket_fields, if: -> (_field_name, obj, _options) { Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(obj.field_type) } do |field|
      field.nested_ticket_fields
    end
  end

  # mobile requires account_id appended name field for android br set options.
  view :form_fields_mobile do
    include_view :private_api_v2
    field :name
  end

  view :channel_fd_api do
    include_view :private_api_v2
    fields :name, :column_name
    field :label do |obj|
      obj.get_label_name(obj, 'ticket')
    end
    field :translated_label_in_portal, name: :label_for_customers
    association :nested_fields, blueprint: ::Ticket::NestedTicketFieldBlueprint, default: [], view: :channel_fd_api do |field|
      field.nested_ticket_fields if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    end
  end

  view :channel_internal do
    include_view :private_api_v2
    field :name, name: :field_name # name field with account_id suffix
    field :prefered_col_name, name: :column_name
    field :field_type, name: :original_field_type # original field type is required for lookup fields
    association :nested_fields, blueprint: ::Ticket::NestedTicketFieldBlueprint, default: [], view: :channel_internal do |field|
      field.nested_ticket_fields if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    end
  end

  # TODO: Support V2: Check if required flexifield_def_entry,
  # dom_type, show_cc, company_cc, cc_options, enable_search, dom_type
  # Do associations for nested_ticket_fields
  view :support_base do
    fields :id, :parent_id, :name, :field_name, :field_type, :dom_type, :description,
           :required, :required_for_closure, :visible_in_portal,
           :editable_in_portal, :required_in_portal, :levels, :flexifield_def_entry_id, :state, :workspace_id

    field(:position) do |field, options|
      field.position(context: options[:current_context])
    end

    field :is_default_field?, name: :default
    field :mini_para_field?, name: :mini_para_field
    field(:choices) { |field, options| choices(field, current_context: options[:current_context] || Account.current ) }
    association :nested_ticket_fields, blueprint: ::Ticket::NestedTicketFieldBlueprint, view: :support
  end

  view :support_new do
    include_view :support_base
    field :translated_label_in_portal, name: :label
    field(:choices) { |field, options| choices(field, current_context: options[:current_context] || Account.current, restrict_to_portal: true) }
    field(:field_options) do |field|
      field.field_options['conditions'] = field.lookup_condition_fields if field.bo_lookup?
      field.field_options
    end
    field :workspace_id
  end

  view :support_show do
    include_view :support_new
    field(:choices) { |field, options| choices(field, options[:ticket], current_context: options[:current_context] || Account.current) }
    field :value do |field, options|
      field.is_default_field? ? options[:ticket].send(field.field_name) : options[:ticket].custom_field_value(field.name)
    end
  end

  view :service_bot do
    fields :id, :field_options
    field :field_display_name, name: :name
    field(:label) { |field| User.current.agent? ? field.label : field.label_in_portal }
    field :field_type, name: :type # REMOVE ONCE FRESHCHANNEL HAS MADE THE CHANGE
    field :field_type
    field :choices do |field|
      Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ? field.api_nested_choice_values : field.api_choices(apply_user_scope: true)
    end
    association :nested_ticket_fields, blueprint: ::Ticket::NestedTicketFieldBlueprint, view: :service_bot, if: ->(_field_name, field, _options) { Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) }
    field :required do |field|
      User.current.agent? ? field.required? : field.required_in_portal?
    end
  end

  view :base_export do
    fields :label, :label_in_portal, :description, :field_type, :position, :required, :visible_in_portal, :editable_in_portal, :required_in_portal, :required_for_closure, :state, :default, :deleted, :api_name, :field_options
    field(:type) { |tf| tf.fetch_type }
    field(:name) { |tf| tf.export_name }
    field(:workspace_api_name) { |tf| tf.workspace.api_name }
    association :level1_choices, blueprint: ::Ticket::PicklistValueBlueprint, view: :config_export, name: :picklist_values_attributes, if: ->(field, _options) { Helpdesk::TicketField::ALL_PICKABLE_TYPES.include?(field.field_type) }
    association :nested_ticket_fields, blueprint: ::Ticket::NestedTicketFieldBlueprint, view: :config_export, name: :levels, if: ->(_field_name, field, _options) { Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) }
    association :field_choice_ws_mappings, blueprint: ::Ticket::FieldChoiceWsMappingBlueprint, view: :config_export, if: ->(field, _options) { field.field_choice_ws_mappings.present? } do |field|
      field.field_choice_ws_mappings.select { |mapping| mapping.workspace.present? && !mapping.workspace.archived? }
    end
    association :ws_field_mappings, blueprint: ::Ticket::FieldWsMappingBlueprint, view: :config_export, unless: ->(field, _options) { field.workspace_field? } do |field|
      field.ws_field_mappings.select { |mapping| mapping.workspace.present? && !mapping.workspace.archived? }
    end
    transform Ticket::TicketFieldTransformer
  end

  view :config_export do
    include_view :base_export
    transform Ticket::TicketFieldTransformer
    field :choices, if: -> (field, _options) { field.source_field? } do
      Ticket::TicketSourceBlueprint.render_as_hash(Account.current.ticket_sources_from_cache, view: :config_export)
    end
    field :shared_category_choices, if: -> (field, _options) { field.field_type == Helpdesk::TicketField::DEFAULT_CATEGORY } do
      Itil::SharedPicklistValueBlueprint.render_as_hash(Account.current.category_field_choices, view: :config_export)
    end
    field :ticket_statuses, name: :ticket_statuses_attributes, if: -> (field, _options) { field.status_field? } do
      ::Ticket::TicketStatusBlueprint.render_as_hash(Account.current.ticket_statuses.visible, view: :config_export)
    end
    association :sections, blueprint: ::Ticket::SectionBlueprint, view: :config_export, if: ->(field, _options) { field.has_sections? }
  end

  view :config_dependencies do
    field :dependencies, if: ->(object, _options) { object.bo_lookup? || object.field_options&.dig('conditions').present? || object.has_section? } do |field, _options|
      Ticket::TicketFieldTransformer.new.transform_dependency(field.attributes.with_indifferent_access, field)
    end

    transform InstanceManagement::DependencyTransformer
  end
end
