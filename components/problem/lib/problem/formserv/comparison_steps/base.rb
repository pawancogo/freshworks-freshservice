# frozen_string_literal: true

module Problem
  module Formserv
    module ComparisonSteps
      class Base
        def self.call(formserv_fields, expected_fields, context = {})
          new(formserv_fields, expected_fields, context).call
        end

        def initialize(formserv_fields, expected_fields, context = {})
          @formserv_fields = formserv_fields
          @expected_fields = expected_fields
          @context = context
        end

        def call
          raise NotImplementedError
        end

        private

        def pass(message: nil)
          { pass: true, message: message }
        end

        def fail_result(message: nil, expected: nil, actual: nil, diff: nil, field_id: nil)
          { pass: false, message: message, expected: expected, actual: actual,
            diff: diff, field_id: field_id }.compact
        end

        def normalize_value(value)
          case value
          when Symbol then value.to_s
          when Numeric then value
          when NilClass then nil
          when TrueClass, FalseClass then value
          else value.to_s
          end
        end
      end
    end
  end
end
