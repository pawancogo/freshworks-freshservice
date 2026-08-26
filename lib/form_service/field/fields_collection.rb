# frozen_string_literal: true
module FormService
  module Field
    class FieldsCollection
      attr_reader :form_context, :payload_fields, :fields

      def initialize(form_context:)
        @form_context = form_context
        @payload_fields = []
        @fields = form_context.get_form.fields.map { |field| FormService::Field::PayloadBuilder.new(template: field).build }
      end

      def add_field(field)
        @payload_fields << field
      end
    end
  end
end
