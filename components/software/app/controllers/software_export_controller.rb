# frozen_string_literal: true
class SoftwareExportController < ExportController
  EXPORT_TYPE_FIELDS = {
    applications: 'filter',
    application_installations: 'application_id',
    application_users: 'application_id',
    asset_installations: 'asset_id'
  }

  before_action { |c| c.requires_feature :cmdb }
  before_action :validate_export_params, :validate_export_privilege, :set_date_filter, only: [:export]

  def export
    params[:exporter_type] = :software
    params[:client_ip] = Thread.current[:client_ip]
    SidekiqWorker.enqueue(Export::Base, params)
    render json: { success: true }
  end

  private

  def validate_export_params
    return if EXPORT_TYPE_FIELDS.key?(params[:export_type].try(:to_sym)) && params.key?(EXPORT_TYPE_FIELDS[params[:export_type].to_sym])
    render json: { success: false }, status: :bad_request
  end

  def validate_export_privilege
    validator = Cmdb::ExportCiRoleValidation.new
    ws_id = case params[:export_type]
    when 'applications'
      filter_hash = ( (params[:filter].present? && params[:filter] != 'all') ? JSON.parse(params[:filter]) : [] )
      validator.extract_workspace_id(filter_hash)
    when 'asset_installations'
      asset = current_account.config_items.find_by(display_id: params[:asset_id])
      raise(ActiveRecord::RecordNotFound) unless asset
      asset.workspace_id
    else
      # for application_installations, application_users export types
      application = current_account.cmdb_applications.find(params[:application_id])
      application.workspace_id
    end
    access_denied and return unless validator.valid?(ws_id)
  end
end
