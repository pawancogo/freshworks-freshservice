# frozen_string_literal: true

module Problem
  module Formserv
    module ComparisonSteps
      class DerivedFields < Base
        def call
          formserv_by_id = index_by_id(@formserv_fields)
          expected_by_id = index_by_id(@expected_fields)

          diffs = []
          ref_keys = %w[form_id field_id]

          expected_by_id.each do |field_id, expected_field|
            formserv_field = formserv_by_id[field_id]
            next unless formserv_field

            expected_derived = read_attr(expected_field, :derived)
            formserv_derived = read_attr(formserv_field, :derived)

            diffs << "field_id=#{field_id} attr=derived expected=#{expected_derived} actual=#{formserv_derived}" if normalize_value(expected_derived) != normalize_value(formserv_derived)

            expected_ref = read_reference(expected_field)
            formserv_ref = read_reference(formserv_field)

            ref_keys.each do |ref_key|
              ev = normalize_value(expected_ref[ref_key])
              av = normalize_value(formserv_ref[ref_key])
              next if ev == av

              diffs << "field_id=#{field_id} ref.#{ref_key} expected=#{ev} actual=#{av}"
            end
          end

          if diffs.empty?
            pass(message: "derived_fields_match")
          else
            fail_result(
              message: "derived_fields_mismatch",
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

        def read_reference(field)
          ref = if field.respond_to?(:reference)
            field.reference
                elsif field.is_a?(Hash)
                  field[:reference] || field["reference"]
          end

          case ref
          when String
            begin
              JSON.parse(ref)
            rescue JSON::ParserError
              {}
            end
          when Hash then ref.transform_keys(&:to_s)
          else {}
          end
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
