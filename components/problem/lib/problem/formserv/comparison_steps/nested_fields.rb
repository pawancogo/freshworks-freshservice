# frozen_string_literal: true

module Problem
  module Formserv
    module ComparisonSteps
      class NestedFields < Base
        def call
          formserv_by_id = index_by_id(@formserv_fields)
          expected_by_id = index_by_id(@expected_fields)
          diffs = collect_nested_field_diffs(expected_by_id, formserv_by_id)
          result_for_diffs(diffs)
        end

        private

        def collect_nested_field_diffs(expected_by_id, formserv_by_id)
          expected_by_id.flat_map do |field_id, expected_field|
            formserv_field = formserv_by_id[field_id]
            next [] unless formserv_field

            nested_diffs_for_field(field_id, expected_field, formserv_field)
          end
        end

        def nested_diffs_for_field(field_id, expected_field, formserv_field)
          expected_nested = extract_nested(expected_field)
          formserv_nested = extract_nested(formserv_field)
          return [] if expected_nested.empty? && formserv_nested.empty?

          count_diff = nested_count_mismatch_diff(field_id, expected_nested, formserv_nested)
          return [count_diff] if count_diff

          nested_ids_mismatch_diffs(field_id, expected_nested, formserv_nested)
        end

        def nested_count_mismatch_diff(field_id, expected_nested, formserv_nested)
          return nil if expected_nested.size == formserv_nested.size

          "field_id=#{field_id} nested_count expected=#{expected_nested.size} actual=#{formserv_nested.size}"
        end

        def nested_ids_mismatch_diffs(field_id, expected_nested, formserv_nested)
          expected_ids = nested_id_set(expected_nested)
          formserv_ids = nested_id_set(formserv_nested)
          missing = expected_ids - formserv_ids
          extra = formserv_ids - expected_ids
          return [] unless missing.any? || extra.any?

          diff_parts = []
          diff_parts << "missing=#{missing.to_a.join(';')}" if missing.any?
          diff_parts << "extra=#{extra.to_a.join(';')}" if extra.any?
          ["field_id=#{field_id} nested_ids #{diff_parts.join(' ')}"]
        end

        def nested_id_set(nested_fields)
          nested_fields.filter_map { |f| normalize_nested_id(read_attr(f, :id)) }.to_set
        end

        def result_for_diffs(diffs)
          if diffs.empty?
            pass(message: "nested_fields_match")
          else
            fail_result(
              message: "nested_fields_mismatch",
              diff: diffs.first(10).join(" | ")
            )
          end
        end

        def index_by_id(fields)
          fields.each_with_object({}) do |field, hash|
            id = read_attr(field, :id)&.to_s
            hash[id] = field if id
          end
        end

        def extract_nested(field)
          if field.respond_to?(:fields)
            Array(field.fields)
          elsif field.is_a?(Hash)
            Array(field[:fields] || field["fields"])
          else
            []
          end
        end

        def normalize_nested_id(id)
          return nil if id.nil?

          id.to_s.sub(/\Asub_level::/, "")
        end

        def read_attr(obj, attr)
          if obj.respond_to?(attr)
            obj.public_send(attr)
          elsif obj.is_a?(Hash)
            obj[attr] || obj[attr.to_s]
          end
        end
      end
    end
  end
end
