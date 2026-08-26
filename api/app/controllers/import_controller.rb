# frozen_string_literal: true
class ImportController < ApiApplicationController
  include ImportCsvUtil
  include Itil::OthersRedis
  include ActionController::DataStreaming
  include DefaultLocaleConcern

  before_action :validate_file, only: [:map_fields]
  before_action :load_file_details, :check_import_status, only: [:enqueue_job]

  def sample_csv
    header_row = header_fields
    send_data header_row.flatten.compact.join(','), filename: "#{import_module}-sample.csv"
  end

  def import_status
    @json_response = { success: true, import_running: import_running?, import_status: current_import_status }.to_json
    render '/json_response', status: :ok
  end

  def map_fields
    store_file
    unless session[import_key]&.[](:file_path)
      @json_response = { success: false, message: I18n.t('imports.api_errors.csv_not_found') }.to_json
      render '/json_response', status: :bad_request and return
    end
    read_file session[import_key][:file_path], true
    fields = transform_form_fields
    headers = header_hash(@rows.first)
    @json_response = { success: true, csv_fields: headers, "#{import_module}_fields" => fields }.to_json
    render '/json_response', status: :ok
  end

  def enqueue_job
    @json_response = { success: false }.to_json
    render '/json_response', status: :bad_request and return unless fields_mapped?
    import_params = build_import_params
    begin
      save_new_import
      set_redis_keys(current_user.id)
      SidekiqWorker.enqueue(worker_job_class, import_params)
      @json_response = { success: true }.to_json
    rescue => e
      Rails.logger.error "Error while enqueuing job: #{e.inspect}"
      cleanup_file(@file_location)
    end
    session.delete(import_key)
    render '/json_response', status: :accepted
  end

  private

  def set_redis_keys(user_id)
    set_others_hash_keys(load_redis_key, [:total, 0, :created, 0, :updated, 0, :failed, 0, :user, user_id, :import_in_progress, true, :started_at, Time.zone.now])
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

  def check_import_status
    return unless import_running?
    @json_response = { success: false, import_running: true }.to_json
    cleanup_file(@file_location)
    render '/json_response', status: :bad_request
  end

  def import_running?
    @import_running ||= import_scoper.present?
  end

  def import_key
    "#{import_module}_import_#{current_account.id}".to_sym
  end

  def header_hash(header_row)
    result = []; i = 0; while i < header_row.length; result << { name: header_row[i]&.strip, id: i, value: @rows.dig(1, i)&.strip }; i += 1; end; result
  end

  def validate_file
    import_file_validator = ImportFileValidation.new(params[cname], import_module)
    render_custom_errors(import_file_validator, true) unless import_file_validator.valid?
  end

  def load_file_details
    unless session[import_key]
      @json_response = { success: false, message: I18n.t('imports.api_errors.csv_not_found') }.to_json
      render '/json_response', status: :bad_request and return
    end
    @file_name = session[import_key][:file_name]
    @file_location = session[import_key][:file_path]
  end

  def store_file
    content = Base64.decode64(params[:content].split(',').last)
    file_path = generate_import_file_path(params[:content_file_name])
    CloudAdapter::Storage.store(file_path, content, S3_CONFIG[:bucket], content_type: params[:content_type])
    session[import_key] = { file_name: params[:content_file_name], file_path: file_path}
  rescue => e
    Rails.logger.error("Error while storing import file: #{e.inspect} backtrace: #{e.backtrace.join("\n")}")
  end

  def generate_import_file_path(filename)
    "import/#{current_account.id}/#{import_module}/#{Time.now.to_i}/#{filename}"
  end

  def build_import_params
    {
      account_id: current_account.id,
      current_user_id: current_user.id,
      import_type: import_module,
      redis_key: load_redis_key,
      file_info: {
        file_name: @file_name,
        file_location: @file_location,
        fields: @field_params
      }
    }
  end

  def header_fields
    raise NotImplementedError
  end

  def transform_form_fields
    raise NotImplementedError
  end

  def import_module
    raise NotImplementedError
  end

  def import_scoper
    raise NotImplementedError
  end

  def load_redis_key
    raise NotImplementedError
  end

  def save_new_import
    raise NotImplementedError
  end

  def worker_job_class
    raise NotImplementedError
  end
end
