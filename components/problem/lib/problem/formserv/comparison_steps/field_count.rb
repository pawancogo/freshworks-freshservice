# frozen_string_literal: true

module Problem
  module Formserv
    module ComparisonSteps
      class FieldCount < Base
        def call
          formserv_count = @formserv_fields.size
          expected_count = @expected_fields.size

          if formserv_count == expected_count
            pass(message: "fields_match")
          else
            fail_result(
              message: "field_count_mismatch",
              expected: expected_count,
              actual: formserv_count
            )
          end
        end
      end
    end
  end
end
