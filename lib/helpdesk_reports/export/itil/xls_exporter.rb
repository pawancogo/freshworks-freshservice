class HelpdeskReports::Export::Itil::XlsExporter < HelpdeskReports::Export::Itil::Base

  def initialize(export_params)
    @file_format = "xls"
    super(export_params)
  end

  private

  def add_to_records(rows)
    headers = @fields
    @no_export_data = false
    @records ||= []
    if group_by_present?
      @prev_group_by_hash ||= { column: @group_by_attr, val: "-----" }
      @group_by_index ||= 0
      rows.each do |group|
        @group_by_hash = { column: @group_by_attr, val: group[@group_by_attr] }
        @merged = false
        if @records.size > 0 && @prev_group_by_hash[:val] != @group_by_hash[:val]
          merge_group_by_column
        end
        inject_group(headers, group[:elements])
        if @merged
          @prev_group_by_hash = @group_by_hash
        end
      end
    else
      add_to_records_without_group_by(headers, rows)
    end
  end

  def inject_group(headers, grouped_elements)
    grouped_elements.each_with_index do |row, i|
      record = []
      row[@group_by_hash[:column]] = @group_by_hash[:val]
      construct_row(headers, row, record)
      if i == 0
        next if @prev_group_by_hash[:val] == @group_by_hash[:val]
        record.unshift(get_merge_cell_data(@group_by_hash[:val]))
      end
      @records << record
    end
  end

  def merge_group_by_column
    wrap_merge_cell(@group_by_index, 0) if @records[@group_by_index].present?
    @group_by_index = @records.size
    @merged = true
  end

  def wrap_merge_cell(row_id, cell_id)
    merge_attr = "ss:MergeDown=\"#{@records.size - 1 - row_id}\""
    @records[row_id][cell_id] = "<ss:Cell ss:Index=\"1\" #{merge_attr}>#{@records[row_id][cell_id]}</ss:Cell>"
  end

  def get_merge_cell_data(val)
    "<ss:Data ss:Type=\"#{(val.is_a? Numeric) ? 'Number' : 'String'}\">#{escape_html_for_xls(val)}</ss:Data>"
  end

  def get_cell(val, cell_index)
    "<ss:Cell ss:Index=\"#{cell_index}\"><ss:Data ss:Type=\"#{(val.is_a? Numeric) ? 'Number' : 'String'}\">#{escape_html_for_xls(val)}</ss:Data></ss:Cell>"
  end

  def construct_row(headers, item, record=[])
    headers.each_with_index { |header, i| 
      next if i == 0 && group_by_present?
      record << get_cell(item[header[:name].to_sym], i+1)
    }
    record
  end

  def add_to_records_without_group_by(headers, items)
    items.each do |item|
      @records << construct_row(headers, item)
    end
  end

  def escape_html_for_xls(val)
    (val.blank? || val.is_a?(Numeric)) ? val : ERB::Util.html_escape(val)
  end

  def perform_export
    @fields = []
    @headers = form_headers
    @records = export_data
    merge_group_by_column if !@records.empty? && group_by_present?
    ERB.new(File.read("#{Rails.root}/app/views/export/itil_custom_report_export.xls.erb")).result(binding)
  end

  def form_headers
    table_headers = @c_report.translate_attributes_list 
    @fields << table_headers[:group_by].symbolize_keys unless table_headers[:group_by].blank?
    table_headers[:attr_list].each do |field|
      @fields << field unless field[:name] == table_headers[:group_by][:name]
      if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?field[:field_type]
        field[:nested_fields].each do |nf|
          nf.symbolize_keys! unless nf.is_a? HashWithIndifferentAccess
          @fields << nf
        end
      end
    end
    @fields.collect {|f| f[:label]}
  end

end
