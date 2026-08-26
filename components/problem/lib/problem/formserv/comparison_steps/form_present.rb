# frozen_string_literal: true

module Problem
  module Formserv
    module ComparisonSteps
      class FormPresent < Base
        def call
          return fail_result(message: "form_data_nil") if @formserv_fields.nil?

          unless @formserv_fields.is_a?(Array)
            return fail_result(
              message: "fields_not_array",
              actual: @formserv_fields.class.name
            )
          end

          pass(message: "form_present")
        end
      end
    end
  end
end
