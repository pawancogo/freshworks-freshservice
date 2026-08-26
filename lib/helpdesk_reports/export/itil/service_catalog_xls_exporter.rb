class HelpdeskReports::Export::Itil::ServiceCatalogXlsExporter < HelpdeskReports::Export::Itil::Base

     attr_accessor :sr_fields,:is_first_in_group,:skipping_indices 

     def initialize(export_params)
     	@sr_fields ||= []
     	@is_first_in_group = []
     	@skipping_indices = { true => [0], false => []}
      @file_format = "xls"
      super(export_params)
     end

    def add_to_records(rows)
      @records ||= []
      headers = @fields
      @no_export_data = false
      if group_by_present?
        @prev_group_by = { :column => @group_by_attr , :val => "------"}
        rows.each do |group|
          @group_by_index ||= 0
          @group_by_hash = { :column => @group_by_attr, :val => group[@group_by_attr] }
          @grp_merged = false
          if @records.size > 0 && @prev_group_by[:val] != @group_by_hash[:val]
          	merge_group_by_column
          end
          inject_group(group,headers)
          if @grp_merged
          	@prev_group_by = @group_by_hash
          end
        end
      else
        add_records_without_group_by(rows,headers)
      end
    end


    def inject_group(group,headers)
      add_records_without_group_by(group[:elements],headers)
    end

    def merge_group_by_column
       wrap_merge_cell(@group_by_index, 0) if @records[@group_by_index]
       @group_by_index = @records.size
       @grp_merged = true
    end

    def add_records_without_group_by(rows,headers)
      @prev_ticket = { :column => :display_id, :val => "-1" }
      @ticket_index ||= 0
      rows.each_with_index do |ticket,itr|
      	tkt_record = []
        @ticket = { :column => :display_id, :val => ticket[:display_id]}
        @merged = false
        if @records.size > 0 && @prev_ticket[:val] != @ticket[:val] && itr > 0
          merge_ticket_columns(headers)
        end
        inject_ticket(headers,ticket,tkt_record)
        if itr == 0 && group_by_present? && @prev_group_by[:val]!= @group_by_hash[:val] #Group by val for
          tkt_record.first.unshift(get_merge_cell_data(@group_by_hash[:val]))
          @is_first_in_group[@ticket_index] = true
        end
        @records = @records + tkt_record
        if @merged
          @prev_ticket = @ticket
        end
      end
      merge_ticket_columns(headers) if @records
    end

    def extract_re_order_fields(selected_fields)
      sr_item_fields = [:service_item,:cost,:item_quantity,:estimated_delivery,:service_category,:item_stage]
      sr_item_fields.freeze
      group_by_attr = @c_report.attributes_list[:group_by][:name].to_sym if group_by_present?
      ordered_fields = []
      selected_fields.delete_if do |field|
      	field_name = (field[:name] || field["name"]).to_sym
        flag = false
        if (sr_item_fields.include?(field_name) || field.key?(:sr_item_id)) && !group_by_attr.eql?(field_name)
           ordered_fields << field
           flag = true
        end
        flag
      end
      @sr_fields = ordered_fields if ordered_fields
      disp = (group_by_present? ? 2 : 1)
      @skipping_indices[true] += (disp..(disp + @sr_fields.length - 1)).to_a
      @skipping_indices[false] += (1..(1 + @sr_fields.length - 1)).to_a
      selected_fields.insert(disp,ordered_fields).flatten!
    end

    def get_cell(val, cell_index)
      "<ss:Cell ss:Index=\"#{cell_index}\"><ss:Data ss:Type=\"#{(val.is_a? Numeric) ? 'Number' : 'String'}\">#{escape_html_for_xls(val)}</ss:Data></ss:Cell>"
    end

    def get_merge_cell_data(val)
       "<ss:Data ss:Type=\"#{(val.is_a? Numeric) ? 'Number' : 'String'}\">#{escape_html_for_xls(val)}</ss:Data>"
    end

    def inject_ticket(headers,ticket,tkt_record)
      ticket[:service_item_fields].each_with_index do |sr_row,r_index|
        record = []
        if r_index == 0 
          headers.each_with_index do |field,i|
          	field_name = (field[:name] || field["name"]).to_sym
            next if i == 0 && group_by_present?
            if ticket.key?(field_name)
              record << get_merge_cell_data(ticket[field_name])
            else 
              value ||= sr_row[field_name]
              record << get_cell(value,i+1)
            end
          end
          @is_first_in_group[@ticket_index] = false 
        else
          offset ||= (group_by_present? ? 3 : 2)
          @sr_fields.each_with_index  do |s_field,i|
          	field_name = (s_field[:name] || s_field["name"]).to_sym
            value = sr_row[field_name]
            record << get_cell(value,i+offset)
          end
        end
        tkt_record << record
      end
    end

    def wrap_merge_cell(row_id, cell_id,disp=1)
        merge_attr = "ss:MergeDown=\"#{@records.size - 1 - row_id}\""
        @records[row_id][cell_id] = "<ss:Cell ss:Index=\"#{cell_id+disp}\" #{merge_attr}>#{@records[row_id][cell_id]}</ss:Cell>"
    end

    def merge_ticket_columns(headers)
      disp = (group_by_present? ? (@is_first_in_group[@ticket_index] ? 1 : 2) : 1)
      t_fields = group_by_present? && !@is_first_in_group[@ticket_index] ? headers.drop(1) : headers
      t_fields.each_with_index do |_field,cell_id|
        next if @skipping_indices[@is_first_in_group[@ticket_index]].include?(cell_id)
        wrap_merge_cell(@ticket_index,cell_id,disp)
      end 
      @ticket_index = @records.size
      @merged = true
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
      extract_re_order_fields(@fields)
      @fields.collect {|f| f[:label]}
    end

    def escape_html_for_xls(val)
      (val.blank? || val.is_a?(Numeric)) ? val : ERB::Util.html_escape(val)
    end

end
