# frozen_string_literal: true

module Task
  module ErrorHandler
    def handle_task_errors(result)
      if business_rule_errors?(result)
        handle_business_rule_errors(result)
      else
        handle_validation_errors(result)
      end
    end

    private

    def business_rule_errors?(result)
      result.options[:business_rule_errors].present?
    end

    def handle_business_rule_errors(result)
      br_errors = result.item.errors[:business_rules].first
      if private_api?
        render_private_api_br_errors(br_errors)
      else
        render_errors(br_errors[:errors])
      end
    end

    def handle_validation_errors(result)
      render_custom_errors(result.item, true)
    end

    def render_private_api_br_errors(br_errors)
      @response_data = br_errors
      render '/response', status: @response_data.delete(:status)
    end
  end
end
