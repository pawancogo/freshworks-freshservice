class Itil::ApiFormFieldBlueprint < ApplicationBlueprint
  extend ::Itil::BlueprintHelpers::FormField
  extend ::Itil::BlueprintHelpers::LookupField
  # need to cleanup public_api and private_api views after deprecation (change_fields api)
  view :public_api do
    field :name do |obj|
      obj.field_display_name
    end
    fields :label, :description, :field_type, :required, :required_for_closure, :position, :workspace_id
    field :is_default_field?, name: :default_field
    field :choices_hash, name: :choices do |obj|
      Itil::ApiItilConstants::DEFAULT_FIELDS.include?(obj.field_type) ? [] : Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(obj.field_type) ?  obj.nested_choices : obj.choices_hash
    end
    fields :created_at, :updated_at
    association :nested_fields, blueprint: Itil::NestedFieldBlueprint, default: [], view: :public_api_index do |field|
      field.nested_fields if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    end
  end

  view :private_api do
    include_view :public_api
    fields :name, :column_name
    field :data_source_label, name: :data_source
    field :label do |obj|
      obj.translated_label
    end
    field :choices_hash, name: :choices do |obj|
      Itil::ApiItilConstants::DEFAULT_FIELDS.include?(obj.field_type) ? [] : Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(obj.field_type) ? obj.translated_nested_choices : obj.choices_hash(true)
    end
    association :nested_fields, blueprint: Itil::NestedFieldBlueprint, default: [], view: :private_api_index do |field|
      field.nested_fields if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    end
  end

  view :public_api_v2 do
    include_view :public_api
    field :choices do |obj|
      Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(obj.field_type) ? obj.api_nested_choice_values : obj.api_choices
    end
    association :nested_fields, blueprint: Itil::NestedFieldBlueprint, default: [], view: :public_api_index_v2 do |field|
      field.nested_fields if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    end
  end

  view :private_api_v2 do
    include_view :public_api_v2
    field(:label) { |obj, options| obj.translated_label(options[:unescape_html]) }
    field :placeholder, if: -> (obj, _options) { Itil::ApiItilConstants::CHANGE_FORM_FIELD_CLASSES.include?(obj.type) }
    field :helptext, if: -> (obj, _options) { Itil::ApiItilConstants::CHANGE_FORM_FIELD_CLASSES.include?(obj.type) }
    field :populate_users, if: -> (obj, _options) {
      Itil::ApiItilConstants::CHANGE_FORM_FIELD_CLASS.include?(obj.type) &&
      Itil::ApiItilConstants::REQUESTER_FIELD.eql?(obj.name)
    }
    field :hint, if: -> (obj, _options) { Itil::ApiItilConstants::CHANGE_FORM_FIELD_CLASSES.include?(obj.type) }
    field :content do |obj|
      # change_planning_fields, problem and release does not support custom_content field as of now hence the class check
      obj.field_options[:content_details] if obj.is_a?(Itil::ChangeField) && obj.content_field?
    end
    field :displayed_to_agents, default: true do |obj|
      # change_planning_fields, problem and release does not support custom_content field as of now hence the class check
      obj.field_options.dig(:meta, :display_to_agents) if obj.is_a?(Itil::ChangeField) && obj.content_field? && obj.field_options
    end
    fields :column_name, :data_source
    field(:choices) { |field, options| choices(field, options) } # public_api_v2 choices are overwritten, so couldn't call super (choices would be evaluated just once)
    association :nested_fields, blueprint: Itil::NestedFieldBlueprint, default: [], view: :private_api_index_v2 do |field|
      field.nested_fields if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    end
    field :lookup_config do |field, options|
      next unless field.all_lookup_field?
      lookup_config(field, options)
    end
    field(:field_type) { |field, options| options[:array_format] ? field.field_type : field_type(field) }
    field :label, name: :export_label do |obj, options|
      obj.translated_label(options[:unescape_html], true)
    end
  end
end
