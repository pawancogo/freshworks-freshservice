# frozen_string_literal: true
module FormService
  module Field
    class FieldOptionsBuilder
      def initialize(template)
        @template = template
      end

      def build
        {}.tap do |hsh|
          hsh[:description] = @template.description
          hsh[:im_api_name] = @template.api_name if @template.try(:api_name)
          hsh[:created_by] = @template.created_by if @template.try(:created_by)
          hsh[:updated_by] = @template.updated_by if @template.try(:updated_by)
          hsh[:meta] = default_meta.to_json
          hsh[:field_type] = @template.field_type
          hsh[:dependent] = !!@template.dependent unless @template.dependent.nil?
        end.compact
      end

      private

      def default_meta
        {
          visible_in_portal: true,
          editable_in_portal: true,
          required_in_portal: false,
          required_for_closure: @template.required_for_closure || false
        }
      end
    end
  end
end
