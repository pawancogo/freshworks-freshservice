class ContactFieldBlueprint < ApplicationBlueprint

  CHANNEL_FIELD_DATA_TYPE_MAP = {
    text: 'single_line_text',
    email: 'single_line_text',
    phone_number: 'single_line_text',
    paragraph: 'multi_line_text',
    decimal: 'decimal',
    url: 'url',
    checkbox: 'checkbox',
    dropdown: 'dropdown',
    dropdown_blank: 'dropdown',
    number: 'number',
    date: 'date'
  }.freeze

  view :channel_api do
    field :name
    field(:label) { |field| field.field_labels(field) }
    field(:field_data_type) { |field| CHANNEL_FIELD_DATA_TYPE_MAP[field.dom_type] }
    field :default_field?, name: :default
  end

  view :support do
    include_view :support_profile
    field :type do |obj|
    	"custom_" + obj.dom_type.to_s
    end
  end

  view :central_skeleton do
    fields :name, :field_type, :column_name, :deleted, :label, :user_field_group_id
  end

  view :central_associations do
    association :user_field_group, blueprint: UserFieldGroupBlueprint, view: :associated_skeleton
  end

  view :support_profile do
    fields :name, :field_type
    field :label_in_portal, name: :label
    field :editable_in_signup, name: :editable
    field :required_in_portal, name: :required
    field :dom_type, name: :type
    field :default_field?, name: :default
    field(:value) { |field| field.default_value }
    field :choices, if: -> (_field_name, field, _options) { field.dom_type.eql?(:dropdown) || field.dom_type.eql?(:dropdown_blank) }
  end

  view :public_api do
    fields :editable_in_signup, :id
    field :name do |fields_hash|
      fields_hash[:name].starts_with?('cf_') ? fields_hash[:name][3..-1] : fields_hash[:name]
    end
    field(:label) { |field| field.field_labels(field) }
    field :position
    field :user_field_group_id, unless: ->(_requester_fields, options) { options[:current_account].old_sandbox? }
    field :required_for_agent, name: :required_for_agents
    field :field_type, name: :type
    field :default_field?, name: :default
    field :editable_in_portal, name: :requesters_can_edit
    field :label_in_portal, name: :label_for_requesters
    field :required_in_portal, name: :required_for_requesters
    field :visible_in_portal, name: :displayed_for_requesters
    field(:created_at) { |field| field.created_at.try(:utc) }
    field(:updated_at) { |field| field.updated_at.try(:utc) }
    transform ContactFieldChoicesTransformer
  end

  view :private_api do
    include_view :public_api
    field :dom_type, name: :dom_type
    field :choices, if: -> (_field_name, field, _options) { field.dom_type.eql?(:dropdown) || field.dom_type.eql?(:dropdown_blank) }
    field :user_field_group_api_name, account_mode: :msp do |cf|
      cf.user_field_group.try(:api_name)
    end
  end

  view :internal_channel do
    field :id
    field :name do |cf|
      cf.name.starts_with?('cf_') ? cf.name[3..-1] : cf.name
    end
    field(:label) { |cf| cf.field_labels(cf) }
    field :field_type, name: :type
    field :default_field?, name: :default
    field(:field_group_visibility) { |cf| cf.user_field_group&.visibility }
    transform ContactFieldChoicesTransformer
  end

  view :config_export do
    fields :name, :label, :label_in_portal, :visible_in_portal, :editable_in_portal, :field_type, :required_for_agent, :required_in_portal, :editable_in_signup, :position, :field_options, :required_for_admin, :editable_by_admin, :visible_in_agent_portal, :editable_in_agent_portal, :required_in_agent_portal, :field_group, :api_name
    field :user_field_group_api_name, unless: ->(_obj, _options) { Account.current.old_sandbox? } do |cf|
      cf.user_field_group.try(:api_name)
    end
    association :custom_field_choices, blueprint: ContactFieldChoiceBlueprint, view: :export, name: :choices, if: ->(field, _options) { field.field_type.eql?(:custom_dropdown) }
  end

  view :config_dependencies do
    association :user_field_group, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end
end
