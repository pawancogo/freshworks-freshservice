# frozen_string_literal: true
class AgentFieldBlueprint < ApplicationBlueprint
    view :public_api do
        exclude :id
        exclude :created_at
        exclude :updated_at
        field :name do |fields_hash|
          fields_hash[:name].starts_with?('cf_') ? fields_hash[:name][3..-1] : fields_hash[:name]
        end
        field :position, unless: ->(_agent_fields, options) { options[:current_account].old_sandbox? }
        field :user_field_group_id, unless: ->(_agent_fields, options) { options[:current_account].old_sandbox? }
        field :label, name: :label_for_admins
        field :required_for_admin, name: :mandatory_for_admins
        field :editable_by_admin, name: :editable_by_admins
        field :label, name: :label_for_agents
        field :editable_in_agent_portal, name: :editable_by_agents
        field :required_in_agent_portal, name: :mandatory_for_agents
        field :visible_in_agent_portal, name: :visible_to_agents
        field :type_as_token, name: :type 
        field :editable, name: :default_field do |fields_hash|
          !fields_hash[:editable]
        end
    end

    view :private_api do
      field :id
      field :name do |fields_hash|
        fields_hash[:name].starts_with?('cf_') ? fields_hash[:name][3..-1] : fields_hash[:name]
      end
      fields :position, :dom_type, :field_type
      field :user_field_group_id
      field :label, name: :label_for_admins
      field :required_for_admin, name: :mandatory_for_admins
      field :editable_by_admin, name: :editable_by_admins
      field :label, name: :label_for_agents
      field :editable_in_agent_portal, name: :editable_by_agents
      field :required_in_agent_portal, name: :mandatory_for_agents
      field :visible_in_agent_portal, name: :visible_to_agents
      field :type_as_token, name: :type
      field :editable, name: :default_field do |fields_hash|
        !fields_hash[:editable]
      end
      field :field_options
  end
end