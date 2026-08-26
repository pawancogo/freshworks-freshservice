class ExportController < ApplicationController
  include Demo::RestrictActions
  include ExportCsvUtil
  # filters for date conversion from dd/mm/yyyy to yyyy-mm-dd
  before_action :set_date_filter , only: [:export_csv]
  before_action :set_export_type, only: [:configure_export, :get_csv_headers]
  before_action :set_workspace, only: :configure_export

  def set_export_type
    @export_type = params[:id]
  end

  def configure_export
    render :partial => get_partial, :locals => {:csv_headers => export_fields, :export_type => @export_type}
  end

  def get_csv_headers
    headers = Itil::ItilModelExtension.send("#{@export_type}_csv_headers")
    headers.each {|h| h[:label] = I18n.t("problem_fields.fields.department_msp") if h[:value].eql?('department_name')} if msp_enabled?
    headers
  end

  def enqueue_job(params)
    SidekiqWorker.enqueue(Export::Base, params)
    flash[:info] = params[:notice_message]
    redirect_to params[:redirect_path] and return if params[:redirect_path].present?
    @json_response = { message: params[:notice_message] }
    render json: @json_response
  end

  private

  def set_workspace
    ws_display_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : params[:workspace_id]
    if ws_display_id.present?
      accessible_ws = User.current.user_workspaces(export_privilege)
      @curr_workspace = Account.current.workspaces_from_cache_by_display_ids[ws_display_id.to_i] if accessible_ws.map(&:display_id).include?(ws_display_id.to_i) || ws_display_id.to_i == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      return access_denied if @curr_workspace.nil?
    else
      @curr_workspace = Account.current
    end
  end

  def export_privilege
    case @export_type
    when 'ci' then :view_ci
    when 'product', 'vendor' then :manage_configuration_settings
    else "view_#{@export_type.pluralize}".to_sym
    end
  end
end
