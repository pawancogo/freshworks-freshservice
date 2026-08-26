# frozen_string_literal: true
module Marketplace
  module SeedCustomFormFields
    def self.create_change_fields(fields)
      Array.wrap(fields).each do |field_hash|
        begin
          Itil::ChangeFieldService.new(field_hash).create_field
        rescue => e
          Rails.logger.error("Error creating field: #{e.class} - #{e.message}")
        end
      end
    end
  end
end
