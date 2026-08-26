class HelpdeskReports::Export::Itil::CsvExporter < HelpdeskReports::Export::Itil::Base
  def initialize(export_params)
    @file_format = 'csv'
    super(export_params)
  end

  private

  # overriding the parent for perf. sake
  def batch_process
    unless @csv.present?
      @csv = CSV.generate do |csv|
        csv << header_row
      end
    end
    super
  end

  def perform_export
    form_headers
    export_data
    @csv
  end

  def add_to_records(rows)
    @no_export_data = false
    @records ||= []
    @csv ||= ''
    rows = level_service_item_fields(rows) if is_service_catalog_export?
    if group_by_present?
      append_groups(rows)
    else
      append_rows(rows)
    end
  end

  def append_rows(rows)
    @csv << CSV.generate do |csv|
      rows.each do |row|
        csv << record(row)
      end
    end
  end

  def append_groups(groups)
    @csv << CSV.generate do |csv|
      groups.each do |group|
        group_by_val = escape_html(sanitize(group[@group_by_attr]))
        group[:elements].each do |row|
          csv << grouped_record(group_by_val, row)
        end
      end
    end
  end

  def get_leveled_record(collection)
    leveled_records ||= []
    collection.each do |tuple|
      service_item_fields = tuple[:service_item_fields] 
      row_without_sr_fields = tuple.except(:service_item_fields)
      service_item_fields.each do |sr_field|
        leveled_records << row_without_sr_fields.merge(sr_field)
      end
    end
    leveled_records
  end

  def level_service_item_fields(result_data)
    if group_by_present?
      result_data.each do |group|
        group[:elements] = get_leveled_record(group[:elements])
      end
      result_data
    else # Without group by
      get_leveled_record(result_data)
    end
  end

  def record(row)
    @fields.collect do |header|
      escape_html(sanitize(row[header[:name].to_sym]))
    end
  end

  def grouped_record(group_by_val, row)
    @fields.each_with_object([group_by_val]) do |header, record|
      record << escape_html(sanitize(row[header[:name].to_sym]))
    end
  end

  def form_headers
    @fields ||= []
    table_headers = @c_report.translate_attributes_list
    if table_headers[:group_by].present?
      @group_by_field = table_headers[:group_by].symbolize_keys
    end
    table_headers[:attr_list].each do |field|
      @fields << field unless field[:name] == table_headers[:group_by][:name]
      next unless Helpdesk::TicketField::ALL_NESTED_FIELDS.include?field[:field_type]
      field[:nested_fields].each do |nf|
        nf.symbolize_keys! unless nf.is_a? HashWithIndifferentAccess
        @fields << nf
      end
    end
  end

  def header_row
    labels = if @group_by_field.present?
               [escape_html(sanitize(@group_by_field[:label]))]
             else
               []
             end
    @fields.each do |field|
      labels << escape_html(sanitize(field[:label]))
    end
    labels
  end

  def escape_html(val)
    if val.blank? || val.is_a?(Numeric) || val.is_a?(Time)
      val
    else
      CGI::unescapeHTML(val.to_s).gsub(/\s+/, ' ')
    end
  end

  def sanitize(data)
    # To avoid formula execution in Excel
    # Removing any preceding @,=,+,- in any field
    if data.blank? || data.is_a?(Numeric) || data.is_a?(Time)
      data
    else
      data.to_s.gsub(/^[@=+-]*/, '')
    end
  end

end
