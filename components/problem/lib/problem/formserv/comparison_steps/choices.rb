# frozen_string_literal: true

module Problem
  module Formserv
    module ComparisonSteps
      class Choices < Base
        CHOICE_ATTRS = %i[id value position].freeze

        def call
          formserv_by_id = index_by_id(@formserv_fields)
          expected_by_id = index_by_id(@expected_fields)
          diffs = collect_choice_diffs(expected_by_id, formserv_by_id)
          result_for_diffs(diffs)
        end

        private

        def collect_choice_diffs(expected_by_id, formserv_by_id)
          expected_by_id.flat_map do |field_id, expected_field|
            formserv_field = formserv_by_id[field_id]
            next [] unless formserv_field

            choice_diffs_for_field(field_id, expected_field, formserv_field)
          end
        end

        def choice_diffs_for_field(field_id, expected_field, formserv_field)
          expected_choices = extract_choices(expected_field)
          formserv_choices = extract_choices(formserv_field)
          return [] if expected_choices.empty?

          count_mismatch = choice_count_mismatch_diff(field_id, expected_choices, formserv_choices)
          return [count_mismatch] if count_mismatch

          expected_by_id = expected_choices.index_by { |c| choice_id(c).to_s }
          formserv_by_id = formserv_choices.index_by { |c| choice_id(c).to_s }
          missing_diff = missing_choice_ids_diff(field_id, expected_by_id, formserv_by_id)
          return [missing_diff] if missing_diff

          choice_attribute_diffs(field_id, expected_by_id, formserv_by_id)
        end

        def choice_count_mismatch_diff(field_id, expected_choices, formserv_choices)
          return nil if expected_choices.size == formserv_choices.size

          "field_id=#{field_id} choices_count expected=#{expected_choices.size} actual=#{formserv_choices.size}"
        end

        def missing_choice_ids_diff(field_id, expected_by_id, formserv_by_id)
          missing = expected_by_id.keys.to_set - formserv_by_id.keys.to_set
          return nil if missing.empty?

          "field_id=#{field_id} missing_choice_ids=#{missing.to_a.join(';')}"
        end

        def choice_attribute_diffs(field_id, expected_by_id, formserv_by_id)
          diffs = []
          expected_by_id.each do |cid, expected_choice|
            formserv_choice = formserv_by_id[cid]
            next unless formserv_choice

            CHOICE_ATTRS.each do |attr|
              ev = normalize_value(read_attr(expected_choice, attr))
              av = normalize_value(read_attr(formserv_choice, attr))
              next if ev == av

              diffs << "field_id=#{field_id} choice_id=#{cid} attr=#{attr} expected=#{ev} actual=#{av}"
            end
          end
          diffs
        end

        def result_for_diffs(diffs)
          if diffs.empty?
            pass(message: "choices_match")
          else
            fail_result(
              message: "choices_mismatch",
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

        def extract_choices(field)
          if field.respond_to?(:choices)
            Array(field.choices)
          elsif field.is_a?(Hash)
            Array(field[:choices] || field["choices"])
          else
            []
          end
        end

        def choice_id(choice)
          read_attr(choice, :id)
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
