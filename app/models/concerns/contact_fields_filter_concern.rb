# frozen_string_literal: true

module ContactFieldsFilterConcern
    extend ActiveSupport::Concern

    included do
      def filter_fields(field_list, conditions)
        field_list.select { |field| conditions.fetch(field.name, true) }
      end

      def contact_field_conditions
        {
          'time_zone' => Account.current.features_included?(:multi_timezone),
          'language' => Account.current.features_included?(:multi_language),
          'change_department_head' => Account.current.portal_config?(:request_for_change)
        }
      end
    end
end
