# frozen_string_literal: true
module Asset
  module Services
    class AssetFieldData < ApplicationService
      attr_accessor :field, :fetch_choices

      def initialize(args = {})
        self.field = args[:field]
        self.fetch_choices = args[:fetch_choices]
      end

      def call
        field['choices'] = Asset::Services::AssetFieldChoices.new(field['field_options']['choices']).call if fetch_choices && field['field_options']['choices']
        field
      end
    end
  end
end
