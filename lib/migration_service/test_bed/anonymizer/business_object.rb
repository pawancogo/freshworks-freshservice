# frozen_string_literal: true

module MigrationService
  module TestBed
    module Anonymizer
      class BusinessObject
        include MigrationService::TestBed::Helper

        def initialize
          @mapper = {}
        end

        def anonmyze(data)
          fake_title = "#{Faker::Commerce.department}_#{Faker::Number.number(digits: 3)}"
          @mapper[fake_title] = data[:title]
          data[:title] = fake_title

          data[:description] = shift_alpha(data[:description]) if data[:description].present?

          data[:fields] = anonymize_fields(data[:fields]) if data[:fields].present?

          data
        end

        private

        def anonymize_fields(fields)
          fields.map do |field|
            field[:label] = shift_alpha(field[:label]) if field[:label].present?
            field
          end
        end

        def original_title(fake_title)
          @mapper[fake_title]
        end
      end
    end
  end
end
