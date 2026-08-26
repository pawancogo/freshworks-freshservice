# frozen_string_literal: true

module Problem
  module Formserv
    module ComparisonSteps
      class FieldIds < Base
        def call
          formserv_ids = extract_ids(@formserv_fields)
          expected_ids = extract_ids(@expected_fields)

          missing_ids = expected_ids - formserv_ids
          extra_ids = formserv_ids - expected_ids

          if missing_ids.empty? && extra_ids.empty?
            pass(message: "field_ids_match")
          else
            diff_parts = []
            diff_parts << "missing_ids=#{missing_ids.join(';')}" if missing_ids.any?
            diff_parts << "extra_ids=#{extra_ids.join(';')}" if extra_ids.any?

            fail_result(
              message: "field_ids_mismatch",
              expected: expected_ids.size,
              actual: formserv_ids.size,
              diff: diff_parts.join(" ")
            )
          end
        end

        private

        def extract_ids(fields)
          fields.filter_map { |f| field_id(f) }.map(&:to_s).to_set
        end

        def field_id(field)
          field.respond_to?(:id) ? field.id : (field[:id] || field["id"])
        end
      end
    end
  end
end
