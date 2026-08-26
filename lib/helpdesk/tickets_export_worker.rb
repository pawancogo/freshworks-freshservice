class Helpdesk::TicketsExportWorker < Struct.new(:export_params)
  require 'axlsx'
  include ::Ticket::TicketField::TicketStatus
  include ExportCsvUtil
  include Rails.application.routes.url_helpers
  include Export::Util
  include Helpdesk::Utils::LocaleMethods
  DATE_TIME_PARSE = [ :created_at, :due_by, :resolved_at, :updated_at, :first_response_time, :closed_at]
  attr_accessor :data_export
  # Temporary workaround for '.' in values
  # Need to check and remove with better fix after Rails 3 migration
  PRELOAD_ASSOCIATIONS = [
                          { :flexifield => { 
                                              :flexifield_def => :flexifield_def_entries 
                                            }}, 
                          :tags,
                          :ticket_body,
                          :ticket_states,
                          :ticket_status,
                          :time_sheets,
                          :requester,
                          :responder,
                          :department
                        ]

  def perform
    begin
      initialize_params
      set_current_user
      set_locale
      check_and_create_export('ticket', get_options)
      file_string = Sharding.run_on_replica { export_file }
      if @no_tickets 
        send_no_ticket_email
      else
        file_string = merge_file_string(file_string, export_params[:format]) if export_params[:merge_workspace] == "true"
        build_file(file_string, "ticket", export_params[:format])
        DataExportMailer.ticket_export({user: User.current,
          domain: export_params[:portal_url],
          url: hash_url(export_params[:portal_url]),
          export_params: export_params,
          portal_name: export_params[:portal_name],
          workspace_migration: export_params[:workspace_migration]
        }).deliver_custom
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
      @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
      send_email_on_failure
    ensure
      I18n.locale = I18n.default_locale
    end
  end

  def get_options
    ::Ticket::TicketDataExport::TicketExportOptionsService.build_options(export_params)
  end

  protected

  def initialize_params
    export_params.symbolize_keys!
    file_formats = ['csv', 'xls', 'xlsx']
    export_params[:format] = file_formats[0] unless file_formats.include? export_params[:format]
  end

  def set_current_user
    user = Account.current.users.find(export_params[:current_user_id])
    user.make_current
    TimeZone.set_time_zone
  end

  def export_file
    return multi_workspace_fields_export if export_params[:export_workspace_fields]
    strip_formula_injection_header
    send("#{export_params[:format]}_export")
  end

  def strip_formula_injection_header
    export_params[:export_fields].each { |k,v| export_params[:export_fields][k] = strip_formula_injection(v) }
  end

  def strip_formula_injection_header_for_workspaces
    export_params[:export_fields].each do |workspace, fields|
      fields.each { |name, label| export_params[:export_fields][workspace][name] = strip_formula_injection(label) }
    end
  end

  def get_fields(export_params)
    export_params[:skip_fields_check] ? export_params[:export_fields].keys.sort : delete_invisible_fields
  end

  def csv_export
    csv_hash = export_params[:export_fields]
    record_headers = export_params[:skip_fields_check] ? export_params[:export_fields].keys.sort : delete_invisible_fields
    csv_string = CSVBridge.generate do |csv|
      csv_headers = record_headers.collect { |header| header.ends_with?("_#{Account.current.id}") ? unescape_html(csv_hash[header]) : csv_hash[header] }
      csv << csv_headers
      ticket_data(csv,record_headers)
    end
    csv_string 
  end

  def xlsx_export
    @xls_hash = export_params[:export_fields]
    @headers = export_params[:skip_fields_check] ? export_params[:export_fields].keys.sort : delete_invisible_fields
    @records = ticket_data(@headers)
    xl_package = Axlsx::Package.new
    wb = xl_package.workbook
    wb.add_worksheet(:name => "Sheet_0") do |sheet|
      sheet.add_row @headers.collect {|header| @xls_hash[header]}
      @records.each do |record|
        sheet.add_row record
      end
    end
    xl_package
  end
  alias_method :xls_export, :xlsx_export

  def ticket_data(records=[],headers)
    @no_tickets = true
    # Initializing for CSV with Record headers.
    @records = records
    permissible_tickets.select(select_query).where(sql_conditions)
      .joins(joins).find_in_batches do |items|
        add_to_records(headers, items)  
    end
    @records
  end

  def generate_csv_data(headers, data, fields_header_map)
    file_string = CSVBridge.generate do |csv|
      if data.blank?
        csv << [ I18n.t('export_data.no_tickets_mail.body') ]
      else
        csv_headers = headers.collect { |header| header.ends_with?("_#{Account.current.id}") ? unescape_html(fields_header_map[header]) : fields_header_map[header] }
        csv << csv_headers
        data.each { |row| csv << row }
      end
    end
    file_string
  end

  def generate_xlsx_data(headers, data, fields_header_map)
    file_string = Axlsx::Package.new
    wb = file_string.workbook
    wb.add_worksheet(name: "Sheet_0") do |sheet|
      if data.blank?
        sheet.add_row [ I18n.t('export_data.no_tickets_mail.body') ]
      else
        sheet.add_row headers.collect { |header| fields_header_map[header] }
        data.each { |row| sheet.add_row row }
      end
    end
    file_string
  end
  alias_method :generate_xls_data, :generate_xlsx_data

  def workspace_fields_headers
    Hash[
      export_params[:export_fields].map do |workspace_id, fields|
        headers = export_params[:skip_fields_check] ? fields.keys.sort : delete_invisible_fields(fields)
        [workspace_id, headers]
      end
    ]
  end

  def workspace_names
    @workspace_names ||= Hash[
      Account.current.workspaces_from_cache.visible.active_workspaces.map do |ws|
        [ws.display_id, ws.name]
      end
    ]
  end

  def workspace_files_data(headers, records)
    files_data = []
    flatten_headers = export_params[:export_fields].values.reduce({}, :merge)
    records.each do |ws, data|
      file_string = send("generate_#{export_params[:format]}_data", headers[ws], data, flatten_headers)
      files_data << [workspace_names[ws.to_i], file_string]
    end
    files_data
  end

  def multi_workspace_fields_export
    strip_formula_injection_header_for_workspaces
    headers = workspace_fields_headers
    records_placeholder = Hash[headers.keys.map { |workspace_id| [workspace_id, []] }] # ws records map - placeholder
    records = ticket_data(records_placeholder, headers)
    workspace_files_data(headers, records)
  end

  def permissible_tickets
    Account.current.tickets.permissible(User.current)
  end

  def add_to_records(headers, items)
    @no_tickets = false
    @records ||= []

    # Temporary workaround for '.' in values
    # Need to check and remove with better fix after Rails 3 migration
    ActiveRecord::Associations::Preloader.new(records: Array(items), associations: column_specific_associations(headers)).call
    items.each do |item|
      record = []
      (export_params[:export_workspace_fields] ? headers[item[:workspace_id].to_s] : headers).each do |val|
        data = (val.eql?("resolution_time_bhrs".freeze) && RESOLVED_STATUSES.exclude?(item.status)) ? nil : safe_field_value(item, val)
        data = export_datetime_format(data) if (DATE_TIME_PARSE.include?(val.to_sym) || "custom_date".eql?(allowed_fields[val])) and data.present?
        record << escape_html(strip_formula_injection(data))
      end
      (export_params[:export_workspace_fields] ? @records[item[:workspace_id].to_s] : @records) << record
    end
  end

  def allowed_fields
    # once migrated to ember export_params[:skip_fields_check] can be removed
    @allowed_fields ||= begin
      Hash[*(export_fields.collect do |key|
        [key[:value], key[:type]].concat( nested_fields_values(key) )
      end).flatten]
    end
  end

  def nested_fields_values(key)
    return [] unless key[:type] == "nested_field"
    key[:levels].collect {|lvl| [lvl[:name], nil ] }
  end

  def delete_invisible_fields(fields = export_params[:export_fields])
    headers = fields.keys.sort
    headers.delete_if{|header_key|
      !allowed_fields.include?(header_key)
    }
    headers
  end

  def sql_conditions
    @sql_conditions ||= begin
      @index_filter =  Account.current.ticket_filters.new(Helpdesk::Filters::CustomTicketFilter::MODEL_NAME).deserialize_from_params(export_params)
      sql_conditions = @index_filter.sql_conditions
      add_date_conditions(sql_conditions)
      add_status_conditions(sql_conditions)
      sql_conditions
    end
  end

  def select_query
    # sql_conditions
    select = "helpdesk_tickets.* "
    select = "DISTINCT(helpdesk_tickets.id) as 'unique_id' , #{select}" if sql_conditions[0].include?("helpdesk_tags.name")
    select
  end

  def joins
    all_joins = @index_filter.get_joins(sql_conditions)
    all_joins[0].concat(%( INNER JOIN helpdesk_ticket_states ON 
                   helpdesk_ticket_states.ticket_id = helpdesk_tickets.id AND 
                   helpdesk_tickets.account_id = helpdesk_ticket_states.account_id))
    all_joins        
  end

  def escape_html(val)
    ((val.blank? || val.is_a?(Integer)) ? val : CGI::unescapeHTML(val.to_s).gsub(/[\s\u00A0]+/, " "))
  end

  def send_no_ticket_email
    DataExportMailer.no_tickets({ user: User.current,
      domain: export_params[:portal_url],
      portal_name: export_params[:portal_name]
    }).deliver_custom
    @data_export.destroy
  end

  def visible_fields
    visible_fields = ["display_id", "status", "created_at", "updated_at", "requester_name"] # removed "due_by", "resolved_at"
    Account.current.ticket_fields(:customer_visible).each { |field| visible_fields.push(field.name) }
    visible_fields
  end

  private

  def add_date_conditions(sql_conditions)
    sql_conditions[0].concat(%(and helpdesk_ticket_states.#{export_params[:ticket_state_filter]} 
      between ? and ?))
    sql_conditions.push(Time.zone.parse(export_params[:start_date]))
    sql_conditions.push(Time.zone.parse(export_params[:end_date]))
  end

  def add_status_conditions(sql_conditions)
    sql_conditions[0].concat(%(and helpdesk_tickets.status in (#{RESOLVED}, #{CLOSED}))
                              ) if export_params[:ticket_state_filter].eql?("resolved_at")
    sql_conditions[0].concat(%(and helpdesk_tickets.status in (#{CLOSED}))
                              ) if export_params[:ticket_state_filter].eql?("closed_at")
  end

  def column_specific_associations(headers)
    headers = export_params[:export_workspace_fields] ? headers.values.flatten : headers
    associations = PRELOAD_ASSOCIATIONS
    associations = [:resolution_notes].concat(PRELOAD_ASSOCIATIONS) if headers.include?('resolution_notes_data')
    associations = [:itil_ticket].concat(associations) if headers.include?('approval_status_name')
    associations
  end

  def send_email_on_failure
    DataExportMailer.data_export_failure({
        from: Helpdesk::EMAIL[:from],
        subject: I18n.t('export_data.export_failure', domain: Account.current.full_domain),
        to: User.current.email,
        content: I18n.t('export_data.ticket_export.failure_error_presence')
      }).deliver_custom
  end

  def merge_file_string(file_string, format = 'csv')
    file_string
  end

  def safe_field_value(item, val)
    item.field_value(val, :value_as_str)
  end
end
