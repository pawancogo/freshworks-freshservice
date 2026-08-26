# frozen_string_literal: true
module ItilBusinessRule
  class ConfigParamsValidation < ApiValidation
    attr_accessor :name, :description, :module_type, :user_type, :form_type, :rule_type, :condition_data, :action_data, :flags, :item_id, :state, :module_id, :action

    def user_type=(value)
      @user_type = value.to_sym
    end

    def module_type=(value)
      @module_type = value.to_sym
    end

    def state=(value)
      @state = value.to_sym
    end

    def form_type=(value)
      @form_type = value.to_sym
    end

    def rule_type=(value)
      @rule_type = value.to_sym
    end

    validates :name, required: true, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, if: -> { @action.eql?(:save_business_rule) }
    validates :description, custom_length: { maximum: ItilBusinessRule::Constants::MAX_LENGTH_DESC }, if: -> { @action.eql?(:save_business_rule) }
    validates :module_type, required: true, custom_inclusion: { in: ItilBusinessRule::Constants::MODULE_TYPES }, if: -> { @action.eql?(:save_business_rule) || @action.eql?(:executor_configs) }
    validates :user_type, required: true, custom_inclusion: { in: ItilBusinessRule::Constants::USER_TYPES }, if: -> { @action.eql?(:save_business_rule) || @action.eql?(:executor_configs) }
    validates :state, required: true, custom_inclusion: { in: ItilBusinessRule::Constants::STATES }, if: -> { @action.eql?(:save_business_rule) }
    validates :item_id, allow_blank: true, numericality: { only_integer: true }, if: -> { @action.eql?(:save_business_rule) }
    validates :form_type, required: true, custom_inclusion: { in: ItilBusinessRule::Constants::FORM_TYPES }, if: -> { @action.eql?(:save_business_rule) || @action.eql?(:executor_configs) }
    validates :rule_type, required: true, custom_inclusion: { in: ItilBusinessRule::Constants::RULE_TYPES }, if: -> { @action.eql?(:save_business_rule) }
    validates :condition_data, required: true, allow_blank: false, if: -> { @action.eql?(:save_business_rule) }
    validates :action_data, required: true, allow_blank: false, if: -> { @action.eql?(:save_business_rule) }
    validates :module_id, required: false, allow_blank: true, numericality: { only_integer: true }, if: -> { @action.eql?(:executor_configs) }
  end
end
