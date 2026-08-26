# encoding: utf-8
module ExportCsvUtil

  include FormatDates
  DATE_TIME_PARSE = [ :created_at, :due_by, :resolved_at, :updated_at, :first_response_time, :closed_at]
  
  def set_date_filter
   if !(params[:date_filter].to_i == TicketConstants::CREATED_BY_KEYS_BY_TOKEN[:custom_filter])
    params[:start_date] = params[:date_filter].to_i.days.ago.beginning_of_day
    params[:end_date] = Time.zone.now.end_of_day.to_s
  else
    params[:start_date] = Time.zone.parse(params[:start_date]).to_s
    params[:end_date] = Time.zone.parse(params[:end_date]).end_of_day.to_s
   end
  end

  def export_fields(is_portal = false, current_context: Account.current)
    csv_headers = build_csv_headers(fetch_flexi_fields(current_context), is_portal)

    return csv_headers unless is_portal

    vfs = visible_fields
    adjust_department_field(vfs)
    update_csv_headers_for_portal(csv_headers, vfs)
  end

  def export_customer_fields type
    return unless ("contact").eql?(type)
    if !Account.current.old_sandbox?
      custom_fields = Current.original_user ? Account.current.contact_form.contact_fields : User.current.viewable_contact_fields
    else
      custom_fields = Account.current.send("#{type}_form").fields
    end
    msp_enabled = Account.current.features_included?(:msp_plugin)
    custom_fields = custom_fields.to_a
    fields_arr = []
    custom_fields.each do |cf|
      fields_arr.push({label: get_label(cf.name, cf.label, msp_enabled), value: get_value(cf.name), type: cf.field_type, selected: false, default_field: cf.default_field?})
    end
    #We need to insert the secondary_email after primary email for now it can be hard coded, if more fields are added before (unlikely) then this will require to change
    fields_arr.insert(4,({label: I18n.t('itil.requester_import.secondary_emails'), value: 'secondary_emails', 
      type: 'secondary_emails', selected: false, default_field: true}))
    fields_arr.push({label: I18n.t('itil.requester_import.extn'), value: 'extn', 
      type: 'default_extn', selected: false, default_field: true})
    fields_arr.insert(0, ({label: I18n.t('itil.requester_import.deleted'), value: 'deleted',
                           type: 'deleted', selected: false, default_field: true}))
    WorkspaceStrategies::Helpers::ExportCommonMethods.fetch(:additional_export_customer_fields, fields_arr)
    fields_arr.delete_if { |x| x[:type].eql?(:default_change_department_head) && !Account.current.portal_config?(:request_for_change) }
    fields_arr
  end

  def export_location_fields
    fields_arr = []
    fields_arr.push({ label: I18n.t('itil.location.location_name'), value: 'name', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.contact_name'), value: 'contact_name', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.email'), value: 'email', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.phone'), value: 'phone', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.address'), value: 'address', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.city'), value: 'city', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.state'), value: 'state', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.country'), value: 'country', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.postal_code'), value: 'zip', default_field: true})
    fields_arr.push({ label: I18n.t('itil.location.is_primary'), value: 'is_primary', default_field: true})

    WorkspaceStrategies::Helpers::ExportCommonMethods.fetch(:additional_export_location_fields, fields_arr)
    fields_arr
  end

  def export_workspace_fields
    fields_arr = []

    fields_arr.push({ label: I18n.t('export_data.workspace.id'), value: 'id', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.name'), value: 'name', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.state'), value: 'state', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.description'), value: 'description', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.updated_at'), value: 'updated_at', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.primary_email_first_name'), value: 'primary_email_first_name', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.primary_email_last_name'), value: 'primary_email_last_name', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.primary_contact_email'), value: 'primary_contact_email', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.primary_contact_phone'), value: 'primary_contact_phone', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.mapped_support_portal_name'), value: 'portal_name', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.mapped_support_portal_url'), value: 'portal_url', default_field: true})
    fields_arr.push({ label: I18n.t('export_data.workspace.email_domains'), value: 'email_domains', default_field: true})

    custom_fields = current_account.workspace_form_from_cache.active_fields.select(&:custom)
    custom_fields.each do |field|
      next unless field.visible.eql?(true)
      fields_arr.push(label: field.label, value: field.name, default_field: false)
    end

    fields_arr
  end

  def export_data(items, csv_hash, is_portal=false)
    csv_string = ""
    unless csv_hash.blank?
      csv_string = CSVBridge.generate do |csv|
        headers = delete_invisible_fields(csv_hash, is_portal)
        csv << headers.collect {|header| csv_hash[header]}
        tickets_data(items, headers, csv)
      end
    end
    
    send_data csv_string, 
            :type => 'text/csv; header=present; charset=utf-8', 
            :disposition => "attachment; filename=tickets.csv"
  end

  def export_xls(items, xls_hash, is_portal=false)
    unless xls_hash.blank?
      @xls_hash = xls_hash
      @headers = delete_invisible_fields(xls_hash, is_portal)
      @records = tickets_data(items, @headers)
    end
  end

  def tickets_data(items, headers, records = [])
    items.each do |item|
      record = []
      headers.each do |val|
        data = item.send(val)
        data = export_datetime_format(data) if DATE_TIME_PARSE.include?(val.to_sym) and data.present?
        record << unescape_html(strip_formula_injection(data))
      end
      records << record
    end
    records
  end

  def strip_formula_injection(data)
    # To avoid formula execution in Excel - Removing any preceding @,=,+,- in any field
    (data.blank? || data.is_a?(Numeric) || data.is_a?(Time) || allowed_text?(data)) ? data : data.to_s.gsub(/^[@=+-]*/, "")
  end

  def unescape_html(data)
    ((data.blank? || (data.is_a? Integer)) ? data : (CGI::unescapeHTML(data.to_s)))
  end

  def delete_invisible_fields(header_hash, is_portal)
    headers = header_hash.keys.sort
    if is_portal
      vfs = visible_fields
      headers.delete_if{|header_key|
        field_name = Ticket::TicketModelExtension.field_name header_key
        true unless vfs.include?(field_name)
      }
    end
    headers
  end

  def get_manager_email(field, record)
    record.safe_send(field)&.email
  end

  private
    def allowed_text?(data)
      # max decimal percision of lat,long is 15
      return false unless data.is_a?(String) && data.size < 50
       # Using below regex which satisfies all conditions negative, location and time offset
      data.to_s.match(/^\s*[-+]?\d+(\.|:)?(\d+)?(\,?\s*[-+]?\d+(\.)?(\d+)?\s*)?$/) ? true : false
    end

    def get_label field_name, field_label, msp_enabled
      return field_label.to_s unless %w(department email reporting_manager change_department_head).include? field_name
      if field_name.eql?('department') 
        translation = 'ticket_fields.fields.department'
        translation += '_msp' if msp_enabled
        I18n.t(translation)
      elsif field_name.eql?('reporting_manager')
        I18n.t('export_data.agents.fields.reporting_manager')
      elsif field_name.eql?('change_department_head')
        I18n.t('contacts.filter_changes_by_department' + (msp_enabled ? '_msp' : ''))
      else # if field_name.eql?('email')
        I18n.t('ticket_fields.fields.primary_email')
      end
    end

    def get_value field_name
      return field_name unless ['department','location_id'].include? field_name
      field_name.eql?('department') ? 'department_names_csv' : 'location_name'
    end

  def fetch_flexi_fields(current_context)
    current_context.active_ticket_fields.all_custom_fields.includes(:flexifield_def_entry)
  end

  def build_csv_headers(flexi_fields, is_portal)
    base_headers = Ticket::TicketModelExtension.csv_headers
    flexi_headers = flexi_fields.map do |ff|
      {
        label: ff.label,
        value: ff.name,
        type: ff.field_type,
        selected: false,
        levels: (is_portal ? ff.translated_nested_levels : ff.nested_levels) || []
      }
    end
    base_headers + flexi_headers
  end

  def adjust_department_field(vfs)
    return unless vfs.key?("department")
    vfs['department_name'] = vfs.delete("department")
  end

  def update_csv_headers_for_portal(csv_headers, vfs)
    csv_headers.each_with_index do |header, index|
      field_name = Ticket::TicketModelExtension.field_name(header[:value])
      if vfs.key?(field_name)
        csv_headers[index][:label] = vfs[field_name].respond_to?(:translated_label_in_portal) ? vfs[field_name].translated_label_in_portal : csv_headers[index][:label]
      else
        csv_headers[index] = nil
      end
    end
    csv_headers.compact
  end
end
