# frozen_string_literal: true

module ItilBusinessRule
  class ConfigBlueprint < ApplicationBlueprint
    include ItilBusinessRule::Constants

    view :condition_data_view do
      association :condition_data, blueprint: ItilBusinessRule::ConditionsBlueprint, view: :condition_data
    end

    view :action_data_view do
      association :action_data, blueprint: ItilBusinessRule::ActionsBlueprint, view: :action_data
    end

    view :business_rule_data do
      include_view :action_data_view
      include_view :condition_data_view
      fields :id, :created_at, :updated_at, :name, :workspace_id, :module_type, :user_type, :form_type,
             :state, :rule_type, :description, :is_reversible, :is_validation
    end

    view :executor_configs do
      association :business_rules, blueprint: ItilBusinessRule::ConfigBlueprint, view: :business_rule_data, default: []
      field :user do |obj|
        Users::Services::PublicInterface.new.user_details_for_business_rules if obj[:business_rules].present?
      end
    end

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
      field :is_clonable do |br_rule|
        cloneable_br_rule?(br_rule)
      end
    end

    view :config_export do
      fields :name, :module_type, :description, :user_type, :form_type, :rule_type, :state, :flags, :rule_data, :position
      transform ItilBusinessRule::InstanceManagement::ExportTransformer
    end

    private

    def self.cloneable_br_rule?(br_rule)
      return true if Users::Acl::PublicInterface.privilege?(privilege: :manage_restricted_field_group_placeholders)
      condition_data = br_rule.rule_data.dig('condition_data', 'all') || br_rule.rule_data.dig('condition_data', 'any')
      restricted_field_present = false
      condition_data.each do |condition|
        restricted_field_present = ItilBusinessRule::Services::FieldValidator.new.restricted_field_present?(condition)
        break if restricted_field_present
      end
      !restricted_field_present
    end
  end
end
