# frozen_string_literal: true

module Problem
  module Formserv
    module ComparisonSteps
      class FieldAttributes < Base
        COMPARABLE_ATTRS = %i[id name label position required deleted column_name].freeze

        def call
          formserv_by_id = index_by_id(@formserv_fields)
          expected_by_id = index_by_id(@expected_fields)

          diffs = []

          expected_by_id.each do |field_id, expected_field|
            formserv_field = formserv_by_id[field_id]
            next unless formserv_field

            COMPARABLE_ATTRS.each do |attr|
              expected_val = normalize_expected(attr, read_attr(expected_field, attr))
              actual_val = normalize_actual(attr, read_attr(formserv_field, attr))

              next if expected_val == actual_val

              diffs << "field_id=#{field_id} attr=#{attr} expected=#{expected_val} actual=#{actual_val}"
            end
          end

          if diffs.empty?
            pass(message: "field_attributes_match")
          else
            fail_result(
              message: "field_attributes_mismatch",
              diff: diffs.first(10).join(" | ")
            )
          end
        end

        private

        def index_by_id(fields)
          fields.each_with_object({}) do |field, hash|
            id = read_attr(field, :id)&.to_s
            hash[id] = field if id
          end
        end

        def normalize_expected(attr, value)
          normalized = normalize_value(value)
          case attr
          when :position
            normalized.is_a?(Numeric) ? normalized + 1 : normalized
          when :deleted, :required
            normalized.nil? ? false : normalized
          when :label, :name
            normalized.is_a?(String) ? normalized.downcase : normalized
          else
            normalized
          end
        end

        def normalize_actual(attr, value)
          normalized = normalize_value(value)
          case attr
          when :label, :name
            normalized.is_a?(String) ? normalized.downcase : normalized
          when :deleted, :required
            normalized.nil? ? false : normalized
          else
            normalized
          end
        end

        def read_attr(field, attr)
          if field.respond_to?(attr)
            field.public_send(attr)
          elsif field.is_a?(Hash)
            field[attr] || field[attr.to_s]
          end
        end
      end
    end
  end
end
