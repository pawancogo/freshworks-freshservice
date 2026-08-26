# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Helpers
      module SupervisorRuleHelper
        DEFAULT_VALUE = %w(--)
        GROUP_DEFAULT_VALUE = %w(-- 0 agent_group)
        SUPPORTED_CUSTOM_FIELDS = %w(custom_text custom_paragraph custom_checkbox custom_number custom_multi_select_dropdown custom_dropdown custom_date custom_decimal custom_lookup custom_multi_lookup nested_field custom_phone_number custom_url)
        CUSTOM_FIELD_FOR_COL_NAME = %w[custom_multi_select_dropdown custom_lookup custom_multi_lookup]
        SPECIAL_ACTION_FIELDS = %w(add_task add_watcher send_email_to_group send_email_to_agent send_email_to_requester add_comment)
        KLASS_TO_ASSOCIATION = {
          User: 'users'
        }.freeze

        def fields_list
          Workspace.current.all_ticket_fields_from_cache
        end

        def field_module_type
          :TicketFieldConfiguration
        end

        def field_choice_module_type
          :TicketPicklistConfiguration
        end

        def field_kind
          :ticket
        end

        def field_data_source(field)
          LookupFields::Constants::DATA_SOURCE_CLASSES[field.data_source]&.to_sym
        end

        def field_column_name(field)
          field.prefered_col_name
        end

        def fetch_by_attribute(field_type, data_kind)
          should_use_name?(field_type, data_kind) ? :name : :prefered_col_name
        end

        def should_use_name?(field_type, data_kind)
          !field_type.in?(CUSTOM_FIELD_FOR_COL_NAME) || ((field_type == 'custom_lookup') && (data_kind == :action))
        end
      end
    end
  end
end
