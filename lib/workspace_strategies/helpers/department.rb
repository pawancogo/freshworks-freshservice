# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Department
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      MSP_IMPORT_FIELDS = [:department_name, :description].freeze

      private

      def allowed_keys
        @allowed_keys ||= %i[permit_fields default_order_by default_order_type import_fields import_notifier_method].freeze
      end

      def msp_permit_fields
        @msp_permit_fields ||= %w(name description custom_fields workspace_id).freeze
      end

      def itsm_permit_fields
        @itsm_permit_fields ||= %w(name description head_user_id prime_user_id domains custom_fields workspace_id).freeze
      end

      def itsm_default_order_by
        :name
      end

      def itsm_default_order_type
        :asc
      end

      def msp_default_order_by
        :updated_at
      end

      def msp_default_order_type
        :desc
      end

      # Allow all custom fields and only MSP_IMPORT_FIELDS
      def msp_import_fields
        _get_import_fields
        .filter { |dep_field| (dep_field[:custom] || MSP_IMPORT_FIELDS.include?(dep_field[:name])) }
        .unshift({ name: :workspace_id, label: I18n.t('department_import.workspace_id'), required: true, custom: false })
      end

      def itsm_import_fields
        _get_import_fields
      end

      def itsm_import_notifier_method
        :notify_departments_import
      end

      def msp_import_notifier_method
        :notify_import
      end

      def _get_import_fields(type = nil)
        fields = Account.current.department_form_from_cache.active_fields.filter_map do |dep_field|
          if dep_field.custom?
            {
              name: dep_field.name.to_sym,
              label: dep_field.label,
              required: dep_field.required,
              custom: true
            }
          else
            fld_name = DepartmentUtil::DEPARTMENT_FIELDS_NAME_MAPPING[dep_field.name.to_sym]
            label_key = DepartmentUtil::DEPARTMENT_IMPORT_FIELDS[fld_name]
            {
              name: fld_name,
              label: I18n.t(label_key),
              required: dep_field.required,
              custom: false
            }
          end
        end
        fields
      end
    end
  end
end
