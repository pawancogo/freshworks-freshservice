# frozen_string_literal: true

module MigrationService
  module TestBed
    module Anonymizer
      class CatalogItem
        include MigrationService::TestBed::Helper

        def initialize
          @mapper = {}
        end

        def anonmyze(data)
          fake_name = "#{Faker::Commerce.product_name}_#{Faker::Number.number(digits: 3)}"
          @mapper[fake_name] = data[:name]
          data[:name] = fake_name

          fake_description = "<p>#{fake_name}</p>\n"
          data[:description] = fake_description

          data[:short_description] = fake_name

          data[:fields] = anonymize_fields(data[:fields]) if data[:fields].present?

          data
        end

        private

        def anonymize_fields(fields)
          fields.map do |field|
            field[:label] = shift_alpha(field[:label]) if field[:label].present?

            field[:choices] = anonymize_choices(field[:choices]) if field[:choices].present?

            field[:fields] = anonymize_fields(field[:fields]) if field[:fields].present?

            field
          end
        end

        def anonymize_choices(choices)
          choices.map do |choice|
            choice[:value] = shift_alpha(choice[:value]) if choice[:value].present?
            choice
          end
        end

        def original_name(fake_name)
          @mapper[fake_name]
        end
      end
    end
  end
end
