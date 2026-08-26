class CiExportController < ExportController

  include Cmdb::CmdbHelper
  include Export::ExportConcern

  before_action :validate_export_privilege, only: :export_csv
  before_action :load_ci_type_from_params, only: [:export_csv, :populate_fields], if: -> { params[:ci_type_id].present? }
  before_action :allow_ci_export?, only: :export_csv
  def get_partial
    "cmdb/items/configure_export"
  end

  def export_fields(is_portal=false)
    fields = get_csv_headers
    if @ci_type
      fields.concat(get_ci_export_fields @ci_type) 
      add_book_value_and_usage_type(fields, @ci_type, current_account)
    end
    fields
  end

  def get_csv_headers
    headers = Asset::FieldsWrapper.new.export_root_field_headers
    headers.each { |h| h[:label] = I18n.t("problem_fields.fields.department_msp") if h[:value].eql?('department_name') } if msp_enabled?
    headers
  end

  def export_csv
    #Handle export in Resque and send a mail to the current user, if the duration selected is more than DATE_RANGE_CSV (in days)
    @export_type = params[:export_type]
    last_ci_export = current_user.data_exports.of_type(:ci)[-2]
    if last_ci_export.blank? || last_ci_export.status == DataExport::EXPORT_STATUS[:completed] || !last_ci_export.last_error.blank?
       flash[:info]  = t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.info"))
    else
       flash[:info]  = t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.already_running"))
    end
    params[:redirect_path] = cmdb_items_path
    params[:exporter_type] = :ci
    enqueue_job params
  end

  def enqueue_job(params)
    SidekiqWorker.enqueue(Asset::CiExportWorker, params)
    redirect_to cmdb_items_path
  end

  def populate_fields
    @export_type = "ci".freeze
    render :partial => "cmdb/items/load_fields_for_export", :locals => {:csv_headers => export_fields }
  end

  private

  def allow_ci_export?
    return true if allow_export?
    Rails.logger.info("Asset Export - exceeded limit for user : #{current_user.id}, Account : #{Account.current.id}")
    flash[:info] = I18n.t('export_data.ci_export.reached_limit')
    redirect_to cmdb_items_path
  end

  def validate_export_privilege
    filter_hash = params[:data_hash].blank? ? [] : JSON.parse(params[:data_hash])
    validator = Cmdb::ExportCiRoleValidation.new
    ws_id = validator.extract_workspace_id(filter_hash)
    return if validator.valid?(ws_id)
    Rails.logger.info("Asset Export - insufficient workspace privilege for user : #{current_user.id}, Account : #{Account.current.id}")
    flash[:info] = t('export_data.ci_export.insufficient_workspace_privilege')
    redirect_to cmdb_items_path and return
  end

  def export_options
    params[:client_ip] = Thread.current[:client_ip]
    params[:asset_inventory_export] = true
    Asset::AssetDataExport::AssetExportOptionsService.build_options(params.to_h)
  end
end
