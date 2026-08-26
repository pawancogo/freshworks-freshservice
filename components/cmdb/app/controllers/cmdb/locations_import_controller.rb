class Cmdb::LocationsImportController < ApplicationController
  include Itil::RedisKeys
  include Itil::OthersRedis
  include ImportUtil

  before_action :load_redis_key, only: [ :create, :status_message ]
  before_action :fetch_import_status, only: [ :status_message ]
  before_action :load_locations_import, only: [ :show_import ]

  def show_import
    if @cmdb_location_import
      load_redis_key
      fetch_import_status
      render json:  {success:  true, content: render_to_string(partial: 'status_page')}
    else
      render json: {success: true, content: render_to_string(partial: 'new_import')}
    end
  end

  def create
    if session[:locations_import].blank? && params[:file].blank?
      show_error( t(:'cmdb.import.flash.no_file') )
    else
      process_location_file
    end
  end

  def status_message
    import_status = get_others_hash_key(@redis_key, :import_in_progress)
    render json: { success: true, status:  ('true'.eql? import_status) , import_status: @current_status, failed_details: @failed_details }.to_json
  end

  private

  def process_location_file
    if session[:locations_import].blank? || !params[:file].blank?
      process_file
    elsif session[:locations_import][:file_path].nil? || session[:locations_import][:file_name].nil? || params[:fields].blank?
      show_error( t(:'cmdb.import.flash.failure') )
    elsif fields_mapped?(:locations_import)
      enqueue_job
    end
  end

  def process_file
    @default_fields = Cmdb::LocationsImportConstant::DEFAULT_FIELDS.keys
    begin
      store_and_read_file
      session[:locations_import][:csv_count] = @rows.size
      if @rows.size < 1
        show_error(t(:'cmdb.import.flash.empty_file'))
      elsif @rows[0].any? { |e| e.blank? }
        show_error(t(:'cmdb.import.flash.file_header_error'))
      else
        render json: {success: true, content: render_to_string(partial: 'map_fields')}
      end
    rescue => e
      ( e.message == FILE_SIZE_ERROR ) ? show_error(t(:'cmdb.import.flash.file_size_greater')) : show_error( t(:'cmdb.import.flash.wrong_format') )
    end
  end

  def store_and_read_file
    store_file(:locations_import, 'locations')
    read_file session[:locations_import][:file_path], true, true, true
  end

  def load_redis_key
    @redis_key = Redis::RedisKeys.key(:cmdb_locations_import, current_account.id)
    @failure_redis_key = Redis::RedisKeys.key(:cmdb_locations_import_failure, current_account.id)
  end

  def fetch_import_status
    @current_status = get_redis_keys
    @failed_details = get_others_redis_list(@failure_redis_key)
    agent_id = get_others_hash_key(@redis_key, :agent)
    @import_agent = current_account.all_users.find(agent_id) if agent_id
  end

  def get_redis_keys
    import_status = get_others_hash_keys(@redis_key)
    {
        total: import_status['total'] || 0,
        added: import_status['added'] || 0,
        updated: import_status['updated'] || 0,
        failed: import_status['failed'] || 0
    }
  end

  def enqueue_job
    locations_params = {
        file_name: @file_name, file_path: @file_location,
        locations: { fields: params[:fields] }
    }
    SidekiqWorker.enqueue(Cmdb::Locations , locations_params)
    current_account.create_locations_import({status: 1})
    reset_redis_keys(@items_count - 1, current_user.id)
    fetch_import_status
    render json: {success: true, content: render_to_string(partial: 'status_page')}
  end

  def show_error(error_msg)
    session.delete(:locations_import)
    render body: error_msg, status: :bad_request and return
  end

  def reset_redis_keys(cis_count, agent_id)
    set_others_hash_keys(@redis_key, [:total, cis_count, :added, 0, :updated, 0, :failed, 0, :agent, agent_id, :import_in_progress, true])
    remove_others_redis_key(@failure_redis_key)
  end

  def load_locations_import
    @cmdb_location_import = current_account.locations_import
  end
end
