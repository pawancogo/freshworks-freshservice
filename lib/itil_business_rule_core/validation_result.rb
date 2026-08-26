# frozen_string_literal: true
module ItilBusinessRuleCore
  class ValidationResult
    attr_reader :success, :response, :errors, :formatted_errors, :private_api

    def initialize(success:, response: nil, errors: nil, private_api: true)
      @success = success
      @response = Hash(response)
      @errors = errors || []
      @private_api = private_api
      @formatted_errors = format_errors
    end

    def success?
      success
    end

    private

    def format_errors
      return nil if errors.blank?

      ItilBusinessRuleCore::ControllerUtil.populate_br_errors(errors, private_api)
    end
  end
end
