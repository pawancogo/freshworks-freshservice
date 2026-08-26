# frozen_string_literal: true
module Software
  class ExportColumnsProvider < ApplicationService
    CONTRACT_VALUE_FILTERS = %w(managed all)

    attr_reader :account, :user, :export_type, :export_params

    def initialize(args)
      @account = args[:account]
      @user = args[:user]
      @export_params = args[:export_params]
      @export_type = export_params[:export_type].singularize
    end

    def call
      begin
          send("#{export_type}_export_columns")
        rescue => e
          Rails.logger.error "Exception on fetching the export columns for type:#{export_type} of account_id:#{account.id} : #{e} - #{e.backtrace[0..5].join("\n")}"
          raise e
        end
    end

    private

    def application_export_columns
      default_columns = Software::SoftwareExportUtils.application_csv_headers
      default_columns.reject! { |f| f[:value] == 'workspace_name' } if Workspace.single_workspace_mode
      default_columns.reject! { |f| f[:value] == 'contract_value' } if !user_has_view_contracts_privilege? || !filter_has_managed_status?
      {
        default_fields: default_columns,
        custom_fields: custom_fields_of_application
      }
    end

    def user_has_view_contracts_privilege?
      user.privilege?(:view_contracts)
    end

    def filter_has_managed_status?
      # export contract_value field only for managed applications
      filter_view = JSON.parse(export_params[:filter]).detect { |filt| filt['condition'].eql?('status_id') }['value'] rescue export_params[:filter]
      filter_view && filter_view.split(',').any? { |filt| CONTRACT_VALUE_FILTERS.include?(filt) }
    end

    def custom_fields_of_application
      account.cmdb_application_form.active_custom_fields.map do |field|
        {
        label: field.label,
        value: field.name,
        type: field.type,
        choices: field.choices.each_with_object({}) { |choice, obj| obj[choice.id] = choice.value }
        }
      end
    end

    def asset_installation_export_columns
      {
        default_fields: Software::SoftwareExportUtils::asset_installation_csv_headers,
        custom_fields: []
      }
    end

    def application_installation_export_columns
      {
        default_fields: Software::SoftwareExportUtils::application_installation_csv_headers,
        custom_fields: []
      }
    end

    def application_user_export_columns
      default_columns = Software::SoftwareExportUtils.application_user_csv_headers
      default_columns += Software::SoftwareExportUtils.application_user_usage_percentage_field_csv_headers if account.saas_management_enabled?
      default_columns.reject! { |h| h[:value] == 'license_name' } unless user_has_view_contracts_privilege?
      application_lookup_name = account.cmdb_applications.permissible(user).find_by(id: export_params[:application_id])&.lookup_name
      # Implementation of export with fields for microsoft 365 integration alone. Check inclusion in DI_USAGE_APPS / alter last condition & relevant method in software_export_utils.rb while extending for other integrations.
      default_columns += ( application_lookup_name.eql?('microsoft 365') ? Software::SoftwareExportUtils.microsoft_365_application_user_csv_headers : Software::SoftwareExportUtils.application_user_additional_fields_csv_headers(application_lookup_name)  ) if application_lookup_name.present?
      {
           default_fields: default_columns,
           custom_fields: []
      }
    end
  end
end
