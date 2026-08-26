# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    module CustomFieldValuesPopulatorHelper
      def generate_custom_field_values(custom_fields)
        custom_fields.each_with_object({}) do |field, custom_field_value_hash|
          if field.field_type == 'nested_field'
            generate_nested_field_value_hash(field, custom_field_value_hash)
          else
            custom_field_value_hash[field.name] = generate_field_value(field)
          end
        end
      end

      private

      def generate_field_value(field)
        case field.field_type
        when 'custom_text'
          Faker::Lorem.sentence(word_count: 1)
        when 'custom_paragraph'
          Faker::Lorem.paragraph
        when 'custom_multi_select_dropdown'
          field.choices.map { |choice| choice[1] }[1..3]
        when 'custom_checkbox'
          [0, 1].sample
        when 'custom_date'
          Time.zone.now
        when 'custom_number'
          Faker::Number.number(digits: 2)
        when 'custom_decimal'
          Faker::Number.decimal(l_digits: 2)
        when 'custom_dropdown'
          field.choices.sample[0]
        end
      end

      def generate_nested_field_value_hash(field, custom_field_value_hash)
        l1 = field.nested_choices_hash.sample
        return unless l1
        l2 = l1[:nested_options]&.sample
        l3 = l2&.dig(:nested_options)&.sample
        custom_field_value_hash[field.name] = l1[:value]
        custom_field_value_hash[field.nested_fields[0].name] = l2[:value] if l2
        custom_field_value_hash[field.nested_fields[1].name] = l3[:value] if l3
      end
    end
  end
end
