class HelpdeskReports::Export::Itil::Base
  
  # NOTE: Expects current_account & current_user to be set prior to usage.
  # USED BY: Regular exports (current_user is the one who enqueues the job) via UI 
  #     & scheduled exports (current_user is the one who creates the schedule)

  include Itil::CustomReports::ReportsHelper
  include Redis::ReportsRedis
  include HelpdeskReports::Constants::Export

  attr_accessor :export_params
  attr_reader :file_format, :scheduled_report, :table_data_limit

  RECORDS_PER_BATCH = 1000
  DUMMY_CONTENT = ""

  def initialize(export_params)
    @export_params = export_params.symbolize_keys
  end

  def export
    begin
      initialize_params
      file_path = generate_and_upload_file
      send_email(get_extra_options, file_path, file_format)
    rescue => e
      HelpdeskReports::Logger.log("Itil::CustomReport Export failed : account_id:#{Account.current.id} report_id:#{export_params[:id]} params:#{export_params.to_json}", e)
      raise e if scheduled_report?
    ensure
      # update_export_status("completed!")
    end
  end

  private
  
  def get_extra_options
    if scheduled_report?
      {
        scheduled_report: true,
        subject: export_params[:subject],
        frequency: export_params[:frequency]
      }
    end
  end

  def update_export_status(status)
    @current_export.send(status) if @current_export
  end

  def scheduled_report?
    @scheduled_report ||= export_params[:scheduled_report]
  end

  def send_email( extra_options, file_path, export_type )
    options = {
      :user          => User.current,
      :domain        => export_params[:portal_url],
      :recipients    => export_params[:to_emails],
      :c_report      => @c_report,
      :destination_type => export_params[:destination_type],
      :file_format    => file_format,
      :description  =>  export_params[:message]
    }
    options.merge!(extra_options) if extra_options
    unless is_data_present?
      Itil::ReportExportMailer.no_report_data(options).deliver_custom
    else
      if @attachment_via_s3
        file_name = file_path.split("/").last.split(".").first
        options.merge!(:export_url => user_download_url(file_name,export_type)) # upload file on S3 and send download link
      else
        options.merge!(file_path: file_path) # Attach file in mail itself
      end
      Itil::ReportExportMailer.report_export(options).deliver_custom
    end
  rescue => e
    HelpdeskReports::Logger.log("Itil::CustomReport send_email failed : account_id:#{Account.current.id} report_id:#{export_params[:id]} params:#{export_params.to_json}", e)
    raise e if scheduled_report?
  ensure
    FileUtils.rm_f(file_path) if file_path
  end

  def generate_and_upload_file
    file = export_file
    build_file(file, file_format, "itil_report_export/#{file_format}")
  end

  def build_file file_string, format, export_type
    filter_name = @c_report.name.first(220).gsub(/[\s+\/]/,'_').underscore
    file_name   = "#{filter_name}-#{Time.now.utc.strftime("%b-%d-%Y-%H:%M")}.#{format}"
    file_path   = generate_file_path("bi_reports", file_name)

    write_file(file_string, file_path)
    # update_export_status("file_created!")
    set_attachment_method(file_path)
    upload_file(file_path, file_name, export_type) if @attachment_via_s3 
    # update_export_status("file_uploaded!")
    file_path
  end

  def generate_file_path type, file_name
    output_dir = "#{Rails.root}/tmp/export/#{Account.current.id}/#{type}/#{@random_hash}" 
    FileUtils.mkdir_p(output_dir)
    "#{output_dir}/#{file_name}"
  end
  
  def upload_file(file_path, file_name, export_type)
    path = "data/helpdesk/#{export_type}/#{Rails.env}/#{Account.current.domain}/#{@today}/#{@random_hash}/#{file_name}"
    file = File.open(file_path)
    write_options = { :content_type => MIME::Types.type_for(file_path).first.content_type,:acl => "public-read" }
    CloudAdapter::Storage.store(path, file, S3_CONFIG[:bucket], write_options)
  end
  
  def set_attachment_method file_path
    size_from_redis    = get_reports_redis_key Redis::RedisKeys::BI_REPORTS_MAIL_ATTACHMENT_LIMIT_IN_BYTES
    max_size_allowed   = size_from_redis ? size_from_redis.to_i : HelpdeskReports::Constants::Export::MAIL_ATTACHMENT_LIMIT_IN_BYTES
    @attachment_via_s3 = File.size(file_path) > max_size_allowed
  end
  
  def set_locale
    I18n.locale = (User.current && User.current.language) ? User.current.language : (Account.current ? Account.current.language : I18n.default_locale)
  end

  def write_file file_string, file_path
    File.open(file_path , "wb") do |f|
      f.write(file_string)
    end
  end

  def user_download_url file_name, export_type
    "#{Account.current.full_url}/itil/custom_report_download/#{@today}/#{@random_hash}/#{export_type}/#{file_name}"
  end

  def set_timezone
    TimeZone.set_time_zone
  end

  def set_default_recipient
    export_params[:to_emails] = [User.current.email] if export_params[:destination_type] == "self"
  end

  def is_data_present?
    !@no_export_data
  end

  def initialize_params
    set_timezone
    set_locale
    set_default_recipient
    set_table_data_limit
    export_params
    set_export_type
    get_c_report
    @today = DateTime.now.utc.strftime('%d-%m-%Y')
    @random_hash = SecureRandom.urlsafe_base64(8)
    # @current_export = Account.current.data_exports.find_by_id(export_params[:data_export_id]) unless scheduled_report?
  end

  def set_export_type
    @current_export_format = file_format
  end

  def get_c_report
    @c_report ||= Account.current.custom_reports.find(export_params[:id])
    @report_dump ||= Marshal.dump(@c_report)
    @c_report = Marshal.load(@report_dump)
  end

  def current_module # used in Itil::CustomReports::ReportsHelper
    @c_report.module_name
  end

  def export_data(records=[])
    @no_export_data = true
    @records = records
    batch_process
    @records
  end

  def export_file
    Sharding.run_on_replica do
      begin
        perform_export
      rescue => e

        HelpdeskReports::Logger.log("Itil::CustomReport Export - scheduled:#{scheduled_report?} - Error generating #{file_format} for export : account_id:#{Account.current.id} report_id:#{export_params[:id]} params:#{export_params.to_json}", e)
        raise e if scheduled_report?
        @no_export_data = true
        DUMMY_CONTENT
      end
    end
  end

  def is_service_catalog_export?
    @is_service_catalog_export ||= @c_report.is_service_catalog_export?
  end

  def batch_process
    if @c_report.attributes_list[:attr_list].present?
      offset = 0
      table_result = get_count_and_table_data({fetch_size: RECORDS_PER_BATCH, offset: offset},@c_report.filter_hash,@c_report.attributes_list[:attr_list],@c_report.attributes_list[:group_by],@current_export_format)
      raise StandardError.new("Itil::CustomReport Export - Table Result Nil") unless table_result
      result_size = table_result["count"].to_i
      result_size = result_size < table_data_limit ? result_size : table_data_limit
      table_data = table_result["table_data"]
      @group_by_attr ||= @c_report.attributes_list[:group_by][:actual_name].to_sym if group_by_present?
      while result_size > 0
        add_to_records(table_data)
        offset += RECORDS_PER_BATCH
        get_c_report
        table_data = get_table_data({fetch_size: RECORDS_PER_BATCH, offset: offset},@c_report.filter_hash,@c_report.attributes_list[:attr_list],@c_report.attributes_list[:group_by],@current_export_format)
        result_size -= RECORDS_PER_BATCH
      end
    end
  end

  def group_by_present?
    @group_by_present ||= @c_report.attributes_list[:group_by].present?
  end

  def set_table_data_limit
    type = scheduled_report? ? :scheduled : :regular
    limit_extension_features = ReportsAppConfig::ITIL_REPORT_CONSTRAINTS[:report_export_table_data_limit].keys - [:default]   
    limit_extension_features.map do |f|
      if Account.current.features_included?(f) 
        @table_data_limit = ReportsAppConfig::ITIL_REPORT_CONSTRAINTS[:report_export_table_data_limit][f][type][file_format.to_sym]
      end
    end
    @table_data_limit ||= ReportsAppConfig::ITIL_REPORT_CONSTRAINTS[:report_export_table_data_limit][:default][type][file_format.to_sym]
  end

end