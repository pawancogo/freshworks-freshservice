# frozen_string_literal: true
class Itil::BusinessObjectImportController < ApiApplicationController
  include ImportCsvUtil
  include Itil::BusinessObjectImportCsvEncoding
  include Itil::OthersRedis
  include Itil::BusinessObject::Helpers

  include ActionController::DataStreaming

  before_action :validate_file, only: [:match_fields]
  before_action :load_file_details, :check_import_status, only: [:enqueue_job]

  def show_import
    if !import_running? && max_import_reached?
      @response_data = { success: false, max_import_reached: true }
    else
      @response_data = { success: true, import_running: import_running?, import_status: current_import_status }
    end
    render '/response'
  end

  def match_fields
    store_file
    read_file(session[bo_import_key][:file_path])
    @fields = transform_fields_for_mapping
    @headers = header_hash(@rows.first)
    if @rows.count > MAX_ALLOWED_IMPORT_RECORDS
      cleanup_file(session[bo_import_key][:file_path])
      @response_data = { success: false, record_count_exceeded: true }
    else
      @response_data = { success: true, csv_fields: @headers, bo_fields: @fields }
    end
    render '/response'
  rescue => e
    @response_data = { success: false, message: e.message}
    render '/response', status: :bad_request
  end

  def enqueue_job
    @response_data = {}
    if fields_mapped?
      import_params = { account_id: current_account.id, current_user_id: current_user.id, redis_key: load_redis_key, business_object: @item.id, file_info: { file_name: @file_name, file_location: @file_location, fields: @field_params } }
      if current_account.business_object_import.new(import_object: @item.id, status: true).save
        set_redis_keys(current_user.id)
        SidekiqWorker.enqueue(Import::BusinessObjectImport, import_params)
        @response_data[:success] = true
      end
    end
    unless @response_data[:success]
      @response_data = { success: false }
      cleanup_file(@file_location)
    end
    session.delete(bo_import_key)
    render '/response'
  end

  def sample_csv
    lego = load_lego_entity
    header_row = [[I18n.t('admin.business_object.export.record_id')]]
    lego.fields.each do |field|
      header_row << get_headers(field)
    end
    send_data header_row.flatten.compact.join(', '), filename: "#{lego.title}-sample.csv"
  end

  private

  def scoper
    Workspace.current.business_objects.includes(:last_updated_user)
  end

  def import_scoper
    current_account.business_object_import
  end

  def validate_file
    return unless params[:content].blank?
    @response_data = { success: false, invalid_file: true }
    render '/response', status: :bad_request
  end

  def check_import_status
    if import_running?
      @response_data = { success: false, import_running: true }
    elsif max_import_reached?
      @response_data = { success: false, max_import_reached: true }
    end
    render '/response' and cleanup_file(@file_location) if @response_data
  end

  def store_file
    content = Base64.decode64(params[:content].split(',').last)
    file_path = "import/#{current_account.id}/business_object/#{@item.id}/#{Time.now.to_i}/#{params[:content_file_name]}"
    CloudAdapter::Storage.store(file_path, content, S3_CONFIG[:bucket], content_type: params[:content_content_type])
    session[bo_import_key] = { file_name: params[:content_file_name], file_path: file_path}
  end

  def transform_fields_for_mapping
    load_lego_entity
    header_fields = ((@rows&.first&.first&.match(/\A(record\s*(id)\z)/i)) ? [ { name: 'record_id', label: 'Record Id', required: true, disabled: true } ] : [])
    @lego_entity.fields.each do |field|
      next unless visible_field?(field)
      if dd_field?(field)
        header_fields << transform_nested_fields(field)
      else
        header_fields << { name: field.name, label: field.label, required: field.required }
      end
    end
    header_fields.flatten
  end

  def transform_nested_fields(field)
    nested_field_hash = []
    field.fields.each do |child_field|
      nested_field_hash << { name: child_field.name, label: I18n.t('admin.business_object.nested_field_label', field_name: field.label, position: child_field.position), required: false }
    end
    nested_field_hash.first[:required] = field.required
    nested_field_hash
  end

  def header_hash(header_row)
    if @rows[1].nil?
      header_row.each_with_index.map { |col_name, col_index| { name: col_name, id: col_index } }
    else
      header_row.each_with_index.map { |col_name, col_index| { name: col_name, id: col_index, value: @rows[1][col_index] } }
    end
  end

  def bo_import_key
    @bo_import_key ||= "bo#{current_account.id}#{params[:id]}".to_sym
  end

  def load_file_details
    unless session[bo_import_key]
      @response_data = { success: false }
      render '/response' and return
    end
    @file_name = session[bo_import_key][:file_name]
    @file_location = session[bo_import_key][:file_path]
  end

  def import_running?
    @import_running ||= import_scoper.where(import_object: @item.id).exists?
  end

  def max_import_reached?
    import_scoper.count >= MAX_ALLOWED_IMPORT
  end

  def load_lego_entity
    @lego_entity = load_entity(@item.lego_entity_id)
  end

  def load_redis_key
    Redis::RedisKeys::BUSINESS_OBJECT_IMPORT % { account_id: current_account.id, business_object_id: @item.id }
  end

  def set_redis_keys(user_id)
    set_others_hash_keys(load_redis_key, [:total, 0, :created, 0, :updated, 0, :failed, 0, :user, user_id, :import_in_progress, true, :started_at, Time.now])
  end

  def current_import_status
    status = get_others_hash_keys(load_redis_key)
    {
      total: status['total'].to_i || 0,
      created: status['created'].to_i || 0,
      updated: status['updated'].to_i || 0,
      failed: status['failed'].to_i || 0,
      user: status['user'] ? current_account.users.find_by(id: status['user'].to_i)&.name : nil,
      started_at: status['started_at']
    }
  end

  def cleanup_file(file_path)
    newrelic_begin_rescue do
      CloudAdapter::Storage.delete(file_path, S3_CONFIG[:bucket])
    end
  end

  def admin_module
    true
  end
end
