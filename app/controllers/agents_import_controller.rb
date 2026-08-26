class AgentsImportController < Admin::AdminController
  include ImportCsvUtil
  include Import::Users::AgentUtil

  before_action :set_type_param, :validate_params, only: [:map_fields, :import_data]
  before_action :file_info, only: :import_data

  def csv
    import_in_progress = current_account.users_import.present?
    respond_to do |format|
      format.json  { render json: { is_import_running: import_in_progress } }
    end
  end

  def map_fields
    import_fields
    @headers = header_hash(@rows.first)
    render :partial => "map_fields"
    rescue
      redirect_to agents_path, flash: { error: t(:'flash.customers_import.wrong_format') }
  end 
  
  def import_data
    if fields_mapped?
      current_account.create_users_import({ status: true, source: Admin::DataImport::IMPORT_TYPE[:agent] })
      SidekiqWorker.enqueue(Import::Agent, worker_params)
      redirect_to agents_path, flash: { info: t(:'flash.import.agents_import_success') }
    else
      redirect_to agents_path
    end
  end

  private

  def validate_params
    session_fields = session[:map_fields]
    if session_fields.nil? || !params[:file].blank?
      redirect_to agents_path, 
          flash: { error: t(:'flash.customers_import.no_file') } if params[:file].blank?
    elsif session_fields[:file_path].nil? || session_fields[:file_name].nil? || params[:fields].blank?
      session.delete(:map_fields)
      redirect_to agents_path, 
          flash: { error: t(:'flash.customers_import.failure') }
    end
  end

  def worker_params
    { 
      account_id: current_account.id,
      email: current_user.email,
      type: USER_TYPE[:agent],
      agents: {
        file_name: @file_name,
        file_location: @file_location,
        fields: @field_params
      }
    }
  end

  def set_type_param
    params[:type] = USER_TYPE[:agent]
  end
end
