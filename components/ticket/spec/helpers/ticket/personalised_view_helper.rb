module Ticket::PersonalisedViewHelper
  include MspContentChange

  def headers_response
    headers = []
    fetch_all_fields.each do |field|
      headers << header_field(field)
    end
    headers
  end

  def header_field(field)
    {
      name: field[:name],
      position: field[:position],
      nested: field[:nested],
      selected: field[:selected],
      fixed: field[:fixed],
      field_type: field[:field_type],
      date_only: field[:date_only],
      frozen: field[:frozen] || false,
      label: get_label_name(field),
      include: field[:association],
      default: field[:default] || false,
      key: field[:key],
      is_sortable: field[:is_sortable] || false,
      sort_key: field[:sort_key]
    }
  end

  def get_label_name(field)
    label = field[:label]
    label = msp_content(label) if %w(requester department_name).include?(field[:name])
    return label unless Current.api_translate?
    field[:default] ? I18n.t(label) : CustomTranslate.label(label)
  end

  def fetch_all_fields
    personalised_columns_view = controller.send('load_personalised_columns')
    header_fields = []
    module_specific_fields = fetch_ticket_fields
    @selected_columns = personalised_columns_view ? personalised_columns_view.data_set["columns"].symbolize_keys! : {}
    @frozen_columns = personalised_columns_view ? personalised_columns_view.data_set['frozen_columns'] : nil
    header_fields.concat(format_fields(::Ticket::ApiTicketConstants.table_ui_columns))
    header_fields.concat(ticket_workload_fields) if Account.current.workload_management_enabled?
    header_fields.concat(ticket_list_enhancement_fields)
    header_fields.concat(format_fields(::Ticket::ApiTicketConstants.xla_ui_column)) if Account.current.itsm_ticket_xla_policy?
    header_fields.concat(module_specific_fields) if module_specific_fields
    fetch_position_and_selected(header_fields) if personalised_columns_view
    header_fields.concat(fetch_category_fields) if Account.current.features_included?(:default_category)
    header_fields += fetch_cust_fields
  end

  def ticket_workload_fields
    format_fields(::Ticket::ApiTicketConstants.workload_table_ui_columns)
  end

  def format_fields(arr_hash)
    arr_hash.map { |c| c.select { |key, _| ::Ticket::ApiTicketConstants::TABLE_UI_FIELDS.include?(key) } }
  end

  def fetch_ticket_fields
    format_fields(::Ticket::ApiTicketConstants.priority_matrix_fields) if Account.current.urgency_impact_present?
  end

  def ticket_list_enhancement_fields
    format_fields(::Ticket::ApiTicketConstants.ticket_filters_v2_columns)
  end

  def table_custom_fields
    Account.current.active_ticket_fields_only.all_custom_fields.includes(:nested_ticket_fields).where.not(field_type: 'custom_paragraph')
  end

  def fetch_cust_fields
    table_custom_fields.each_with_object([]) do |field,res|
      position =  @selected_columns[field.name.to_sym]
      h = {
        name: field.name,
        label: field.label,
        selected: !!position,
        position: position,
        field_type: field.field_type,
        custom: true,
        frozen: frozen_field?(field.name),
        key: "custom_fields.#{field.field_display_name}"
      }
      h[:date_only] = true if field.field_type.to_sym == :custom_date && field.date_only?
      field.nested_field? && field.safe_send(:nested_ticket_fields).each do |nf|
        h[:nested] ||= []
        position =  @selected_columns[nf.name.to_sym]
        selected = !!position
        h[:selected_child_position] = position if selected
        nf_hash = {
          name: nf.name,
          label: (nf.label ? CustomTranslate.label(nf.label) : nf.label),
          selected: selected,
          position: position,
          frozen: frozen_field?(nf.name),
          key: "custom_fields.#{nf.field_display_name}"
        }
        h[:nested] << nf_hash
      end
      res << h
    end
  end

  def fetch_position_and_selected(header_fields)
    header_fields.map! do |column|
      position = @selected_columns[column[:name]]
      column[:position]  = position
      column[:selected] =  (column[:fixed] || !!position)
      column[:frozen] = frozen_field?(column[:name])
      column
    end
  end

  def fetch_category_fields
    [::Ticket::ApiTicketConstants.category_fields.each_with_object({}) do |field, res|
      position = @selected_columns[field[:name]]
      if field[:name] == :category
        category_hash = {
          name: field[:name],
          label: field[:label],
          selected: !!position,
          position: position,
          frozen: frozen_field?(field[:name]),
          key: field[:name],
          default: field[:default]
        }
        category_hash[:is_sortable], category_hash[:sort_key] = true, category_hash[:name]
        res.merge!(category_hash)
        next
      end
       res[:nested] ||= []
       res[:selected_child_position] = position if position
       nf_hash = {
        name: field[:name],
        label: field[:label],
        selected: !!position,
        position: position,
        frozen: frozen_field?(field[:name]),
        key: field[:name]
      }
      nf_hash[:is_sortable], nf_hash[:sort_key] = true, nf_hash[:name]
       res[:nested] << nf_hash
    end]
  end

  def frozen_field?(column)
    @frozen_columns.nil? ? false : @frozen_columns.include?(column.to_s)
  end
end