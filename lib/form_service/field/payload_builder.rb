# frozen_string_literal: true
module FormService
  module Field
    class PayloadBuilder
      def initialize(template:)
        @template = template
      end

      # @template.fields - FormService::Field::Template
      # @template.choices - FormService::FieldChoices::Template
      def build
        field = {
          label: @template.label,
          name: @template.name,
          placeholder: '',
          type: resolved_type,
          position: @template.position,
          required: @template.required == true,
          deleted: @template.try(:deleted) || false,
          custom: @template.try(:default_field?) == false,
          field_options: FieldOptionsBuilder.new(@template).build,
          fields: build_fields,
          visible: !!@template.visible,
          choices: FormService::FieldChoices::PayloadBuilder.new(choice_list: Array(@template.choices)).build
        }

        field[:id] = @template.id.to_s if @template.id.present?
        field[:column_name] = @template.column_name if @template.column_name.present?
        field
      end

      private

      def resolved_type
        @template.try(:type_key) ? ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[@template.type_key.to_sym] : @template.try(:type)
      end

      def build_fields
        return [] if @template.fields.blank?

        @template.fields.map { |field_template| FormService::Field::PayloadBuilder.new(template: field_template).build }
      end
    end
  end
end
