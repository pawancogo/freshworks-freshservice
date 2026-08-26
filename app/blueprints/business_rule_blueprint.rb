# frozen_string_literal: true
class BusinessRuleBlueprint < ApplicationBlueprint
  include BusinessRules::Constants

  view :associated_skeleton do
    fields :name
    field :workspace_id

    field :module_type do |item|
      MODULE_TYPE.key(item.module_type)
    end
  end

  view :skeleton do
    include_view :associated_skeleton

    fields :item_id

    field :user_type do |item|
      USER_TYPE.key(item.user_type)
    end

    field :form_type do |item|
      FORM_TYPE.key(item.form_type)
    end

    field :state do |item|
      STATE.key(item.state)
    end

    field :rule_type do |item|
      RULE_TYPE.key(item.rule_type)
    end
  end

  view :public_api_show do
    include_view :skeleton
    fields :description, :condition_data, :action_data
    field :reversible?, name: :is_reversible
    field :validation?, name: :is_validation
  end

  view :private_api_index do
    include_view :skeleton
    fields :id, :position
    field :is_clonable, unless: -> (_obj, _options) { Account.current.old_sandbox? } do |br_rule|
      validate_restricted_fields(br_rule)
    end
  end

  view :private_api_filtered_index do
    include_view :private_api_index
    fields :condition_data, :action_data
    field :workspace_id
    field :reversible?, name: :is_reversible
    field :validation?, name: :is_validation
  end

  view :config_export do
    fields :name, :module_type, :description, :user_type, :form_type, :rule_type, :state, :flags, :rule_data, :position
    field(:item_id) { |br| br.associated_item&.api_name }
    transform BusinessRuleTransformer
  end

  view :config_dependencies do
    transform BusinessRuleTransformer.new({dependency: true})
    association :associated_item, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end

  private

  def self.validate_restricted_fields(br_rule)
    return true if User.current.privilege?(:manage_restricted_field_group_placeholders)
    restricted_private_fields = Account.current.contact_form.all_contact_fields - Account.current.contact_form.contact_fields
    restricted_field_names = restricted_private_fields.map(&:name)
    condition_data = br_rule.rule_data.dig('condition_data', 'all') || br_rule.rule_data.dig('condition_data', 'any')
    # Iterate through the conditions
    condition_data.each do |condition|
      # Check if 'evaluate_on' matches any of the specified values
      if %(current_user requester requested_for).include?(condition['evaluate_on'])
        # Check if the condition's field name is restricted
        return false if restricted_field_names.include?(condition['name'])
      end
    end
    # If no restricted field was found or condition was met, return true
    true
  end
end
