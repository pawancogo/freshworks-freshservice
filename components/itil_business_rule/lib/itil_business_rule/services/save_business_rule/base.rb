# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module SaveBusinessRule
      class Base < ApplicationService
        def initialize(current_module:, scoper_class: ItilBusinessRule::ListBusinessRulesService, params_sanitizer: ItilBusinessRule::ConfigParamsSanitizer, params_validator: ItilBusinessRule::ConfigParamsValidation, delegator: ItilBusinessRule::ConfigDelegatorValidation)
          @current_module = current_module
          @scoper_class = scoper_class
          @params_sanitizer = params_sanitizer
          @params_validator = params_validator
          @delegator = delegator
        end

        private

        def scoper
          @scoper ||= @scoper_class.new(current_module: @current_module, ws_context: true).default_scoper
        end

        def sanitize_params
          @params_sanitizer.new(params: @params).sanitize
        end

        def validate_params
          validator = @params_validator.new(@params.merge({action: :save_business_rule}))
          validation_success?(validator)
        end

        def delegator_validation(item)
          validator = @delegator.new(item)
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

        def assign_params(item)
          item.assign_attributes(@params)
          item
        end

        def save_item(item)
          item.save ? success(item) : failure(item)
        end
      end
    end
  end
end
