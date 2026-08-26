# frozen_string_literal: true

module SkillCore
  module Skillsets
    module ErrorHandler
      def render_skillset_errors(failure_response)
        formatted_errors = ErrorHelper.format_error(failure_response.errors, {})

        errors = ErrorHelper.build_error_response(formatted_errors)
        merge_error_details(errors, failure_response)

        @response_data = {
          description: ErrorConstants::ERROR_MESSAGES[:validation_failure],
          errors: errors
        }

        @errors = formatted_errors

        log_error_response(@errors)
        render '/response', status: error_response_status
      end

      private

      def merge_error_details(errors, failure_response)
        failure_response.errors.zip(errors).each do |error, err|
          details = error.options.dig(:details)
          err.merge!(details) if details.present?
        end
      end
    end
  end
end
