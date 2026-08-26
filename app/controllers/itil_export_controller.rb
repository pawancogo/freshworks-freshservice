class ItilExportController < ExportController
  
  include Itil::Export::ExportHelper
  before_action :sanitize_params, only: :export_ics
  
  def get_partial
    "itil/shared/configure_export"
  end

  def export_fields(is_portal=false)
    get_export_fields(@curr_workspace, @export_type)
  end

  def export_csv
    #Handle export in Resque and send a mail to the current user, if the duration selected is more than DATE_RANGE_CSV (in days)
    @export_type = params[:export_type]
    if CommonConstants::ITIL_MODULES.include?(@export_type.to_sym)
      export_path = "itil_#{@export_type.pluralize}_path".freeze
      params[:redirect_path] = send(export_path)
      load_selected_filter
      params[:notice_message] = t("export_data.#{@export_type}_export.info")
      params[:exporter_type] = :itil
      params[:legacy_export] = true
      enqueue_job params
    end
  end

  def export_ics
    params[:exporter_type] = :calendar
    params[:filter] = params[:filter].split(',')
    params[:format] = 'ics'
    params[:notice_message] = t("export_data.change_export.info")
    enqueue_job params
  end

  def load_selected_filter
    session_id = session[:session_id]
    params[:filter_name].blank? ? params.merge!(:filter_name => 
      get_tickets_redis_key("ITIL_#{@export_type.upcase}_FILTERS:#{current_account.id}:#{current_user.id}:#{session_id}")
      ) : params[:filter_name]
  end

  private

  def sanitize_params
    start_date, end_date = Time.zone.parse(params[:start_date]), Time.zone.parse(params[:end_date]).end_of_day
    max_ends_on = start_date + 6.months
    params[:start_date] = start_date.to_s
    params[:end_date] = (end_date > max_ends_on) ? max_ends_on.to_s : end_date.to_s
    params.permit(*Change::ApiChangeWindowConstants::CHANGE_PLANNING_INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS, *controller_specific_fields, export_type: [:change])
  end

  def controller_specific_fields
    %w(advanced_data_hash).freeze
  end
end
