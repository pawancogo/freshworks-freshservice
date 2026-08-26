class Helpdesk::ArchivedTicketsExportWorker < Struct.new(:export_params)
  include Helpdesk::Utils::LocaleMethods
  include ExportCsvUtil
  include Export::Util
  include ::Ticket::TicketField::TicketStatus
  include ::Ticket::ExportCommonMethods

  def perform
    begin
      initialize_params
      set_current_user(export_params[:current_user_id])
      check_and_create_export('archive_ticket')
      file_string = Sharding.run_on_replica { generate_csv_record_file }
      if @no_tickets
        send_no_ticket_email
      else
        s3_url = build_csv_file(file_string)
        execute_lego_export_api(CGI.escape(s3_url))
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
      @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
      send_email_on_failure
    end
  end

  protected

  def initialize_params
    export_params.symbolize_keys!
    @current_account ||= Account.current
    export_params[:format] = 'csv'
  end

  def build_csv_file(file_string)
    file_name = "archive_tickets.csv"
    @out_dir ||= "#{Rails.root}/tmp/#{Account.current.id}/archived_ticket_export/#{@data_export.id}"
    FileUtils.mkdir_p(@out_dir) unless File.exist?(@out_dir)
    file_path = File.join(@out_dir, file_name)
    write_file(file_string, file_path)
    s3_path = "data/archived_ticket_export/#{Account.current.id}/#{@data_export.id}/#{file_path.split('/').last}"
    upload_in_s3(file_path, s3_path)
    s3_url = CloudAdapter::Storage.url_for(s3_path, S3_CONFIG[:bucket], expires_in: 1400, secure: true)
    s3_url
  end

  def execute_lego_export_api(s3_url)
    begin
      headers = Lego::ArchivedEntity.safe_send(:request_headers)
      lego_entity_id = Account.current.ticket_archival_lego_entityid_from_cache
      request_url = LEGO_CONFIG["lego_url"] + "/#{lego_entity_id}/records/export?src=#{s3_url}"
      response = RestClient.post(request_url, {}, headers)
      res_data = JSON.parse(response.body)
      if !res_data['job_id'].nil?
        meta_data = {
          export_type: 'list_view',
          start_date: export_params[:start_date],
          end_date: export_params[:end_date],
          portal_url: export_params[:portal_url],
          portal_name: export_params[:portal_name],
          export_fields: export_params[:export_fields],
          skip_fields_check: export_params[:skip_fields_check]
        }
        @data_export.token = res_data['job_id']
        @data_export.meta = meta_data.to_json
        @data_export.save
      end
      Rails.logger.info("EntityId - #{lego_entity_id} -- #{Account.current.id} Lego List Export API response: #{res_data.inspect}")
    rescue => e
      Rails.logger.info("EntityId - #{lego_entity_id} -- #{Account.current.id} Exception while execution Lego List Export API #{e.message}")
    end
  end

  def generate_csv_record_file
    record_headers = ['Record Id']
    csv_string = CSVBridge.generate do |csv|
      csv << record_headers
      ticket_data(csv,record_headers)
    end
    csv_string
  end

  def ticket_data(records=[],headers)
    @no_tickets = true
    @records = records
    Account.current.archived_tickets.permissible(User.current).where(sql_conditions).limit(DataExport::ARCHIVED_TICKET_EXPORT_LIMIT).find_in_batches do |items|
      add_to_records(headers, items)
    end
    @records
  end

  def add_to_records(headers, items)
    @no_tickets = false
    @records ||= []
    items.each do |item|
      @records << [item.lego_uuid]
    end
  end

  def sql_conditions
    @sql_conditions ||= begin
      @index_filter =  Helpdesk::Filters::CustomArchivedTicketFilter.new(Helpdesk::Filters::CustomArchivedTicketFilter::MODEL_NAME).deserialize_from_params(export_params)
      sql_conditions = @index_filter.sql_conditions
      add_date_conditions(sql_conditions)
      sql_conditions
    end
  end

  private

  def add_date_conditions(sql_conditions)
    sql_conditions[0].concat(%(and ticket_archived_data.#{export_params[:ticket_state_filter]}
      between ? and ?))
    sql_conditions.push(Time.zone.parse(export_params[:start_date]))
    sql_conditions.push(Time.zone.parse(export_params[:end_date]))
  end

  def send_no_ticket_email
    DataExportMailer.no_tickets({
      user: User.current,domain: export_params[:portal_url],
      portal_name: export_params[:portal_name]
    }).deliver_custom
    @data_export.destroy
  end
end
