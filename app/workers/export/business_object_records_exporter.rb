# frozen_string_literal: true
class Export::BusinessObjectRecordsExporter < Export::Exporter
  include Itil::BusinessObject::Helpers

  def initialize(export_params)
    super(export_params)
    @look_up_ids = export_params[:lookup_fields]
    @lego_entity_id = export_params[:lego_entity_id]
    @dropdown_hash = Hash.new
    @nested_field_hash = Hash.new
    @lego_records = Array.new
  end

  def get_all_lego_records
    next_page_link = nil
    loop do
      records = fetch_lego_records(@lego_entity_id, next_page_link, @lego_entity)
      @lego_records << records[:records]
      next_page_link = records[:next_page_link]
      break unless next_page_link
    end
    @lego_records.flatten!
  end

  def form_headers
    csv_headers = [I18n.t('admin.business_object.export.record_id')]
    service_item_ids = bo_catalog_item_ids(@lego_entity.fields)
    @lego_entity.fields.each do |field|
      csv_headers << get_headers(field)
      if dropdown_field?(field)
        @dropdown_hash[field.name] = construct_dropdown_hash(field, service_item_ids) || []
        @dropdown_hash[field.name] << {custom_dropdown: custom_dropdown_field?(field)}
      end
      @nested_field_hash[field.name] = construct_dependent_field_hash(field, service_item_ids) || [] if dd_field?(field)
    end
    csv_headers.flatten.compact.map { |header_field| strip_formula_injection(header_field.titleize) }
  end

  # Results will be written to multiple files based on load in future
  def csv_export
    load_lego_entities
    construct_lookup_source if @asset_lookup_fields.present? || @sr_lookup_fields.present?
    csv_string = CSV.generate do |csv|
      csv << form_headers
      export_data(csv)
    end
    csv_string
  end

  def load_lego_entities
    @lego_entity = load_entity(@lego_entity_id)
    get_all_lego_records
    @look_up_ids ? get_lookup_fields : @lego_entity.fields
  rescue
    raise 'Error :: Fetching data from Lego services'
  end

  def export_data(records = [])
    @records = records
    add_records(@lego_records)
    @records
  end

  def send_no_export_data_email
    ws = @current_workspace.global_workspace? ? Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id] : @current_workspace
    mail_params = {
      user: @current_user,
      domain: export_params[:host],
      export_type: @export_type,
      start_date: (export_params[:start_date]).to_date,
      end_date: (export_params[:end_date]).to_date,
      account: @current_account,
      export_params: export_params.merge({from_email: ws.default_friendly_email})
    }
    DataExportMailer.no_export_data(mail_params).deliver_custom
    @item.destroy
  end

  def send_export_data_mail
    ws = @current_workspace.global_workspace? ? Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id] : @current_workspace
    mail_params = {
      user: @current_user,
      workspace: ws,
      domain: export_params[:host],
      url: hash_url,
      export_type: @export_type,
      start_date: (export_params[:start_date]).to_date,
      end_date: (export_params[:end_date]).to_date,
      account: @current_account,
      export_params: export_params.merge({from_email: ws.default_friendly_email})
    }
    DataExportMailer.data_export(mail_params).deliver_custom
  end

  def add_records(all_records)
    @no_export_data = false if all_records.length > 0
    all_records.each_slice(50) do |records|
      records.each do |record|
        row = [record.dig(:data, :bo_display_id)]
        @lego_entity.fields.each do |field|
          next unless visible_field?(field)
          case field.type.to_sym
          when :TEXT, :NUMBER, :PARAGRAPH
            row << record.dig(:data, field.name.to_sym)
          when :AUTO_COMPLETE, :RELATIONSHIP, :DROPDOWN
            row << fetch_autocomplete_field_values(record, field)
          when :SECTION
            row << fetch_dd_field_values(record, field)
          when :DATE
            row << record.dig(:data, field.name.to_sym)
          when :DATE_TIME
            row << to_utc_time(record.dig(:data, field.name.to_sym), LEGO_DATE_TIME_FORMAT)
          end
        end
        row.flatten!
        row.map! { |data| strip_formula_injection(data) }
        @records << unescape_html(row)
      end
    end
  end

  def fetch_autocomplete_field_values(record, field)
    if autocomplete_field?(field) || relationship_field?(field)
      fetch_lookup_field_values(record, field)
    elsif dropdown_field?(field)
      fetch_dropdown_field_values(record, field)
    end
  end

  def fetch_dd_field_values(record, field)
    dd_values = Array.new
    nested_field_values = @nested_field_hash[field.name]
    is_service_item = service_item_dropdown?(field)
    is_shared_field = shared_fields_dropdown?(field)
    field.fields.each do |sec_field|
      dd_values << nil and next unless nested_field_values.present?
      value = get_dd_field_value(is_service_item, record.dig(:data, sec_field.name.to_sym), nested_field_values, is_shared_field)
      if value.present?
        dd_values << value.first[:value]
        nested_field_values = value.first[:nested_options]
      else
        dd_values << nil
        nested_field_values = []
      end
    end
    dd_values
  end

  def get_dd_field_value(service_item_dropdown, sec_field_id, nested_field_values, shared_field_dropdown = false)
    key = :id
    unless service_item_dropdown || shared_field_dropdown
      key = :display_id
      sec_field_id = sec_field_id.to_i
    end
    nested_field_values.select { |x| x[key].eql?(sec_field_id) }
  end

  def fetch_lookup_field_values(record, field)
    if user_lookup_field?(field)
      fetch_user_lookup_values(record, field.name.to_sym)
    elsif field.field_options['source_id'].to_i.eql?(LOOKUP_ID_BY_NAME[:location])
      fetch_location_lookup_values(record, field.name.to_sym)
    else
      fetch_other_lookup_values(record, field)
    end
  end

  def fetch_user_lookup_values(record, field_name)
    user_values = [record.dig(:data, field_name, :email), record.dig(:data, field_name, :value)]
    user_values << record.dig(:data, field_name, :id) if @look_up_ids
    user_values
  end

  def fetch_location_lookup_values(record, field_name)
    @locations ||= Hash[@current_account.cmdb_locations.pluck(:id, :name)]
    location_value = [@locations[record.dig(:data, field_name).to_i]]
    if @look_up_ids
      location_value << (location_value.first ? record.dig(:data, field_name) : nil)
    end
    location_value
  end

  def fetch_other_lookup_values(record, field)
    values = []
    field_name = field.name.to_sym
    values << record.dig(:data, field_name, :value)
    return values unless @look_up_ids
    # only for asset and service item lookup source, display id will be exported
    if LOOKUP_ID_BY_NAME[:asset].eql?(field.field_options['source_id'].to_i)
      values << @asset_display_id_hash[record.dig(:data, field_name, :id).to_i]
    elsif LOOKUP_ID_BY_NAME[:service_item].eql?(field.field_options['source_id'].to_i)
      values << @sr_display_id_hash[record.dig(:data, field_name, :id).to_i]
    else
      values << record.dig(:data, field_name, :id)
    end
    values
  end

  def fetch_dropdown_field_values(record, field)
    if service_item_dropdown?(field)
      dropdown_value = @dropdown_hash[field.name].select { |x| x[:id] == record.dig(:data, field.name.to_sym) }
      dropdown_value.empty? ? nil : dropdown_value.first[:value]
    elsif requester_dropdown?(field)
      fetch_requester_dropdown_value(record, field)
    elsif shared_fields_dropdown?(field)
      fetch_shared_fields_dropdown_value(record, field)
    else
      fetch_tpcr_dropdown_value(record, field)
    end
  end

  def fetch_requester_dropdown_value(record, field)
    return record.dig(:data, field.name.to_sym) if Account.current.co_lookup_field_type? && field.type.eql?('DROPDOWN')
    key, output_key, record_value = (@dropdown_hash[field.name].last[:custom_dropdown] ? [:display_id, :value, record.dig(:data, field.name.to_sym).to_i] : [:value, :name, record.dig(:data, field.name.to_sym)&.to_sym])
    dropdown_value = @dropdown_hash[field.name].select { |x| x[key] == record_value }
    dropdown_value.present? ? dropdown_value.first[output_key].dup : nil
  end

  def fetch_shared_fields_dropdown_value(record, field)
    record_value = record.dig(:data, field.name.to_sym)
    dropdown_value = @dropdown_hash[field.name].select { |x| x[:id] == record_value }
    dropdown_value.empty? ? nil : dropdown_value.first[:value]
  end

  def fetch_tpcr_dropdown_value(record, field)
    return record.dig(:data, field.name.to_sym) if Account.current.co_lookup_field_type? && field.type.eql?('DROPDOWN')
    key = (@dropdown_hash[field.name].last[:custom_dropdown] ? :display_id : :id)
    dropdown_value = @dropdown_hash[field.name].select { |x| x[key] == record.dig(:data, field.name.to_sym).to_i }
    dropdown_value.empty? ? nil : dropdown_value.first[:value]
  end

  def get_lookup_fields
    @asset_lookup_fields = []
    @sr_lookup_fields = []
    @lego_entity.fields.each do |field|
      next if field.deleted || !field.visible || !(autocomplete_field?(field) || relationship_field?(field))
      @asset_lookup_fields << field.name.to_sym if field.field_options['source_id'].to_i.eql?(LOOKUP_ID_BY_NAME[:asset])
      @sr_lookup_fields << field.name.to_sym if field.field_options['source_id'].to_i.eql?(LOOKUP_ID_BY_NAME[:service_item])
    end
  end

  def get_lookup_field_values
    @asset_values = []
    @sr_values = []
    @lego_records.each do |record|
      @asset_lookup_fields.each { |field_name|  @asset_values << record[:data][field_name][:id] }
      @sr_lookup_fields.each { |field_name|  @sr_values << record[:data][field_name][:id] }
    end
  end

  def construct_lookup_source
    @asset_display_id_hash = {}
    @sr_display_id_hash = {}
    get_lookup_field_values
    @asset_values.compact.uniq.each_slice(100) { |asset_ids| @asset_display_id_hash.merge!(Hash[@current_account.config_items.active.where(id: asset_ids).pluck(:id, :display_id)]) }
    @sr_values.compact.uniq.each_slice(100) { |sr_ids|  @sr_display_id_hash.merge!(Hash[@current_account.catalog_items.where(id: sr_ids).pluck(:id, :display_id)]) }
  end
end
