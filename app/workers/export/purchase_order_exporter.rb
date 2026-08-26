# frozen_string_literal: true

class Export::PurchaseOrderExporter < Export::Exporter
  include CustomFields::Constants
  include FormatDates
  include DateTimeFormatter
  include Helpdesk::Utils::LocaleMethods

  def form_headers
    set_locale
    # @default_fields has the default fields for all purchase order
    @default_fields = Pom::PurchaseOrderModelExtension.safe_send("#{@export_type}_csv_headers", @current_account)
    @item_fields = Pom::PurchaseOrderModelExtension.safe_send("#{@export_type}_items_csv_headers")
    @details_fields = Pom::PurchaseOrderModelExtension.safe_send("#{@export_type}_cost_details_csv_headers")
    @unique_custom_fields = []
    @custom_fields = all_custom_fields
    @fields_map = form_fields_map
    @dropdown_fields_map = dropdown_fields_map
    all_headers
  end

  def all_custom_fields
    Account.current.purchase_order_form.custom_fields
  end

  def form_fields_map
    fields_map = {}
    @custom_fields.each do |field|
      fields_map["#{field.name}_#{field.label}"] = field.name
      @unique_custom_fields.push(field)
    end
    fields_map
  end

  def dropdown_fields_map
    fields_map = {}
    @custom_fields.each do |field|
      next unless field.type == Pom::PurchaseOrderFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
      choice_map = {}
      field.choices.each do |choice|
        choice_map[choice.id] = choice.value
      end
      fields_map[field.name] = choice_map
    end
    fields_map
  end

  def all_headers
    labels = []
    @default_fields.each do |default_header|
      labels << rename_header_if_required(default_header[:label].to_s)
    end
    @unique_custom_fields.each do |custom_header|
      labels << custom_header.label.capitalize.to_s
    end
    @item_fields.each do |item_header|
      labels << rename_header_if_required(item_header[:label].to_s)
    end
    @details_fields.each do |details_header|
      labels << rename_header_if_required(details_header[:label].to_s)
    end
    labels
  end

  def rename_header_if_required(col_name)
    @unique_custom_fields.map(&:label).include?(col_name) ? "#{col_name}_1" : col_name
  end

  def get_fields_keys
    fields_key = []
    @default_fields.each do |field|
      fields_key << field[:value].to_s
    end
    @item_fields.each do |field|
      fields_key << field[:value].to_s
    end
    @details_fields.each do |field|
      fields_key << field[:value].to_s
    end
    fields_key
  end

  def export_data(records = [])
    @no_export_data = true
    @records = records
    batch_process
    @records
  end

  def batch_process
    purchase_order_filter = export_params[:filter]
    add_to_records(fetch_purchase_orders(purchase_order_filter))
  end

  def add_to_records(purchase_orders)
    return if purchase_orders.length <= 0
    @no_export_data = false
    begin
      purchase_orders.each do |purchase_order|
        get_fields_data(purchase_order)
        get_line_item_data(purchase_order)
      end
    rescue => e
      NewRelic::Agent.notice_error(e, {custom_params: {description: 'Error occurred while exporting Purchase Order data'}})
    end
  end

  def get_fields_data(purchase_order)
    c = []
    @default_fields.each do |field|
      if ['expected_delivery_date'].include? field[:value]
        c.append(formated_date(get_data(purchase_order, field[:value]), {format: :short_day_separated, include_year: true}))
      else
        c.append(escape_html(strip_formula_injection(get_data(purchase_order, field[:value]))))
      end
    end

    @unique_custom_fields.each do |unique_field|
      field_name = @fields_map["#{unique_field.name}_#{unique_field.label}"]
      if field_name.present?
        if unique_field.field_type.eql? :custom_date
          if get_custom_data(purchase_order, field_name)
            c.append(escape_html(strip_formula_injection(get_custom_data(purchase_order, field_name).strftime('%F'))))
          else
            c.append(nil)
          end
        elsif unique_field.field_type.eql? :custom_dropdown
          if get_custom_dropdown_data(purchase_order, field_name)
            c.append(escape_html(strip_formula_injection(get_custom_dropdown_data(purchase_order, field_name))))
          else
            c.append(nil)
          end
        else
          c.append(escape_html(strip_formula_injection(get_custom_data(purchase_order, field_name))))
        end
      end
    end

    # adding first line item to this line
    purchase_order.items.limit(1).each do |first_item|
      @item_fields.each do |field|
        c.append(escape_html(strip_formula_injection(get_line_item(first_item, field[:value]))))
      end
    end

    @details_fields.each do |field|
      c.append(escape_html(strip_formula_injection(get_data(purchase_order, field[:value]))))
    end
    @records << c
  end

  def get_line_item_data(purchase_order)
    # adding remaining line items
    purchase_order.items.offset(1).each do |purchase_order_item|
      line_item_data = []
      append_empty(line_item_data, @default_fields.size + @unique_custom_fields.size)
      @item_fields.each do |field|
        line_item_data.append(escape_html(strip_formula_injection(get_line_item(purchase_order_item, field[:value]))))
      end
      append_empty(line_item_data, @details_fields.size)
      @records << line_item_data
    end
  end

  def append_empty(arr, count)
    arr.fill(nil, arr.size, count)
  end

  def get_data(purchase_order, key)
    append = ''
    prepend = ''
    formatted_value = nil
    if key == 'total_cost'
      prepend = @current_account.currency_symbol.to_s
      formatted_value = purchase_order.format_amount(purchase_order.send(key))
    elsif key == 'conversion_rate'
      prepend = AccountConstants::CURRENCY_ISO[@current_account.currency_symbol].to_s
    elsif %w(shipping_cost converted_total_cost).include? key
      prepend = purchase_order.currency_symbol.to_s
      formatted_value = purchase_order.format_amount(purchase_order.send(key))
    elsif %w(discount_percentage tax_percentage).include? key
      append = '%'
    elsif key == 'workspace_id'
      formatted_value = purchase_order.workspace&.name
    end
    prepend + (formatted_value || purchase_order.send(key).to_s) + append
  end

  def get_custom_data(purchase_order, field_name)
    purchase_order.custom_field[field_name]
  end

  def get_custom_dropdown_data(purchase_order, dropdown_field_name)
    choice_id = purchase_order.custom_field[dropdown_field_name]
    @dropdown_fields_map[dropdown_field_name][choice_id.to_s] if choice_id
  end

  def get_line_item(purchase_order_item, key)
    append = ''
    prepend = ''
    formatted_value = nil
    if key == 'cost'
      prepend = purchase_order_item.order.currency_symbol.to_s
      formatted_value = purchase_order_item.order.format_amount(purchase_order_item.send(key))
    elsif key == 'tax'
      append = '%'
    end
    prepend + (formatted_value || purchase_order_item.send(key).to_s) + append
  end

  def fetch_purchase_orders(filters)
    purchase_orders = []
    batch_size = 1000
    page = 1
    loop do
      if filters.present?
        filter_params = {
            wf_page: page,
            wf_per_page: batch_size,
            order_type: Pom::Constant::DEFAULT_ORDER_TYPE_EXPORT,
            order_by: Pom::Constant::DEFAULT_ORDER_BY,
        }
        filter_params[:filter] = ActiveSupport::JSON.decode(filters) if filters.present? && filters != 'all'
        records = @current_account.purchase_orders.permissible(@current_user).filter_records(params: filter_params, filter: '::Pom::PurchaseOrderFilter')
        purchase_orders.concat records
      end
      page += 1
      break if records.size < batch_size
    end
    purchase_orders
  end
end
