# frozen_string_literal: true
# app/domains/form_service/field/template.rb
module FormService
  module Field
    class Template
      ATTRIBUTES = %i[
           id
           label
           name
           type
           type_key
           description
           api_name
           field_type
           choices
           required
           position
           default_field?
           visible_in_portal
           editable_in_portal
           required_in_portal
           required_for_closure
           deleted
           fields
           dependent
           visible
           column_name
         ].freeze

      ATTRIBUTES.each do |attr|
        define_method(attr) { @attributes[attr] }
        define_method("#{attr}=") { |value| @attributes[attr] = value }
      end

      def initialize(**attrs)
        @attributes = attrs.slice(*ATTRIBUTES)
      end
    end
  end
end
