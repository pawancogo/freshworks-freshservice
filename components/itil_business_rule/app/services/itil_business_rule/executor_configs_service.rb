# frozen_string_literal: true
module ItilBusinessRule
  class ExecutorConfigsService < ApplicationService
    def initialize(params:, action:, params_validator: ItilBusinessRule::ConfigParamsValidation, form_factory_class: ItilBusinessRule::Services::ExecutorConfigs::FormFactory, delegator: ItilBusinessRule::EntityValidator)
      @params = params
      @params_validator = params_validator
      @form_factory_class = form_factory_class
      @delegator = delegator
      @action = action
    end

    def call
      validation_result = validate_params
      return validation_result unless validation_result[:success]
      sanitize_fields
      delegator_result = success
      delegator_result = delegator_validation if @params[:module_id].present?
      delegator_result[:success] ? success(list_executor_configs) : delegator_result
    end

    private

    def sanitize_fields
      @params[:user_type] = @params[:user_type].to_sym
      @params[:form_type] = @params[:form_type].to_sym
      @params[:module_type] = @params[:module_type].to_sym
      return if @params[:module_id].blank?
      @params[:module_id] = @params[:module_id].to_i
    end

    def list_executor_configs
      business_rules = form.executor_configs_as_json.map(&:deep_symbolize_keys)
      { business_rules: business_rules }
    end

    def form
      @form_factory_class.build(@params)
    end

    def validate_params
      validator = @params_validator.new(@params.merge({action: @action}))
      validation_success?(validator)
    end

    def delegator_validation
      validator = @delegator.new(@params)
      validation_success?(validator)
    end

    def validation_success?(validator)
      validator.valid? ? success : failure(validator)
    end

    def failure(item)
      { success: false, item: item }
    end

    def success(item = nil)
      { success: true, item: item }
    end

    def entity_validation_response

    end
  end
end
