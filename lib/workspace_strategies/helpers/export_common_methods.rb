# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module ExportCommonMethods
      include ApplicationHelper
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[additional_export_customer_fields department_fields additional_export_location_fields no_archived_ws_query].freeze
      end

      def itsm_additional_export_customer_fields(fields_arr)
        nil
      end

      def msp_additional_export_customer_fields(fields_arr)
        fields_arr.insert(0, { label: CustomTranslate.by_strategy('export_data.workspace_fields.workspace_id'), value: 'workspace_id', default_field: true })
        fields_arr.insert(1, { label: CustomTranslate.by_strategy('export_data.workspace_fields.workspace_name'), value: 'workspace_name', default_field: true })
      end

      def itsm_department_fields(fields)
        fields << { name: "name", label: msp_content_change('itil.departments.name'), default_field: true}
        fields << { name: "head_id", label: msp_content_change('itil.departments.head_name'), default_field: true}
        fields << { name: "prime_user_id", label: I18n.t('itil.departments.prime_user'), default_field: true}
        fields << { name: "description", label: I18n.t('itil.departments.description'), default_field: true}
        fields << { name: "domain_names", label: I18n.t('integrations.whmcs.domains'), default_field: true}
        fields
      end

      def msp_department_fields(fields)
        fields << { value: 'workspace_id', label: CustomTranslate.by_strategy('export_data.workspace_fields.workspace_id'), default_field: true}
        fields << { value: 'workspace_name', label: CustomTranslate.by_strategy('export_data.workspace_fields.workspace_name'), default_field: true}
        fields << { value: 'name', label: I18n.t('itil.departments.name'), default_field: true}
        fields << { value: 'description', label: I18n.t('itil.departments.description'), default_field: true}
        fields
      end

      def itsm_additional_export_location_fields(fields_arr)
        fields_arr
      end

      def msp_additional_export_location_fields(fields_arr)
        fields_arr.insert(0, { label: I18n.t('export_data.client_fields.client_id'), value: 'workspace_id', default_field: true})
        fields_arr.insert(1, { label: I18n.t('export_data.client_fields.client_name'), value: 'workspace_name', default_field: true})
      end

      def itsm_no_archived_ws_query(query, _association)
        query
      end

      def msp_no_archived_ws_query(query, association)
        query.joins(association).where.not('workspaces.state = ?', ::Workspace::ARCHIVED_STATE)
      end

      def current_account
        Account.current
      end
    end
  end
end
