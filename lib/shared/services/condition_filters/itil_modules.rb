# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      class ItilModules < Shared::Services::ConditionFilters::Base
        private

        def post_process_field_info(field_info)
          nested_fields = field_info.delete(:nested_field_detailed_info)
          push_field_info_to_choices(field_info)
          return if nested_fields.blank?

          nested_fields.each do |nested_field|
            push_field_info_to_choices(nested_field)
          end
        end
      end
    end
  end
end
