# frozen_string_literal: true

module FormService
  module FieldChoices
    class Template
      ATTRIBUTES = %i[
           id
           display_id
           value
           position
           deleted
           custom
           api_name
           destroy
           dependent_ids
           parent_id
           parent_type
         ].freeze

      ATTRIBUTES.each do |attr|
        define_method(attr) { @attributes[attr] }
        define_method("#{attr}=") { |value| @attributes[attr] = value }
      end

      def initialize(**attrs)
        @attributes = attrs.slice(*ATTRIBUTES)
      end

      def choice_options
        {
          name: value,
          deleted: deleted,
          api_name: api_name,
          display_id: display_id,
          parent_id: parent_id,
          parent_type: parent_type
        }
      end
    end
  end
end
