# frozen_string_literal: true
module Users
  module Services
    module ConditionFilters
      class CurrentUser < Shared::Services::ConditionFilters::UserModules
        def conditions_data
          load_conditions
          @module_data
        end

        private

        def module_name
          :current_user
        end

        def fields_in_module
          user_fields
        end

        def user_fields
          fields = Users::Services::PublicInterface.new.contact_fields_for_privileged_user
          fields.reject { |fld| Users::Services::ConditionFilters::FieldsData::Constants::USER_WHITELISTED_FIELDS.include?(fld.name) }
        end

        def meta_fields_present?
          true
        end

        def meta_fields_detailed_info
          meta_fields_hash = user_association_fields_hash
          meta_fields_list.each do |field|
            push_field_info_to_choices(meta_fields_hash[field.to_sym].call) if meta_fields_hash.key?(field.to_sym)
          end
          workspace_meta_info
        end

        def meta_fields_list
          WorkspaceStrategies::Helpers::UserField.fetch(:filter_component_meta_fields)
        end
      end
    end
  end
end
