module Itil::SchedulesHelper
  include Itil::ConstructLookupField
  include Itil::LookupMethods

  ELEMENT_BUILDERS = {
    "date" => :build_date_component,
    "decimal" => :build_decimal_component,
    "requester" => :build_requester_component,
    "email" => :build_email_component,
    "text" => :build_text_component,
    "number" => :build_text_component,
    "paragraph" => :build_paragraph_component,
    "dropdown" => :build_dropdown_component,
    "dropdown_blank" => :build_dropdown_blank_component,
    "nested_field" => :build_nested_field_component,
    "hidden" => :build_hidden_component,
    "content" => :build_content_component,
    "checkbox" => :build_checkbox_component,
    "html_paragraph" => :build_html_paragraph_component
  }.freeze

  # rubocop:disable Rails/HelperInstanceVariable, Rails/OutputSafety, Cop/CopDisableFinder
  def construct_schedule_ticket_component(_form_builder, schedule, object_name, field, field_label, dom_type, required, field_value = "", field_name = "", _in_portal = false , is_edit = false, pl_value_id = nil)
    dom_type = determine_dom_type(field, dom_type)
    element_class = build_component_class(required, dom_type, field)
    field_label = build_field_label(field_label, required)
    field_name = determine_field_name(field_name, field)
    object_name = build_object_name(object_name, field)
    label = build_label_tag(object_name, field, pl_value_id, field_label)
    workspace_id = schedule.try(:workspace_id)

    element = build_component_by_dom_type(dom_type, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id)

    element_class = field.has_section? ? " dynamic_sections" : ""
    content_tag :li, element.html_safe, class: " #{ dom_type } #{ field.field_type } field" + element_class
  end

  def prepare_schedule_arrays
    month_array = []
    day_array = []
    date_array = []

    (1..12).each do |i|
      month_array << [I18n.t('date.abbr_month_names')[i], Date::MONTHNAMES[i].downcase]
    end

    (0..6).each do |i|
      day_array << [I18n.t("itil.schedule.relative.week_days.#{Date::DAYNAMES[i].downcase}"), Date::DAYNAMES[i].downcase, I18n.t('date.day_names')[i]]
    end

    (1..31).each do |i|
      date_array << [I18n.t('itil.schedule.relative.day_option', day: i), i]
    end
    date_array << [I18n.t('itil.schedule.last_day'), -1]
    {
      month_array: month_array,
      day_array: day_array,
      date_array: date_array
    }
  end

  def formatted_start_date(schedule, edit)
    date = edit ? (schedule.schedule_data[:start_date]&.to_date || schedule.schedule_data[:one_time_schedule_date]&.to_date || schedule.created_at.to_date) : Time.zone.now
    account_date_format(date, 'date')
  end

  def update_schedule_data(schedule)
    return unless schedule.schedule_data[:start_hour].blank? && schedule.schedule_data[:hour].present?
    schedule.schedule_data[:start_hour] = schedule.schedule_data[:hour]
    schedule.schedule_data[:start_min] = schedule.schedule_data[:min]
  end

  def migrate_old_schedule(schedule)
    return if schedule.schedule_data[:every].present? || schedule.frequency != 1
    months_count = schedule.schedule_data.dig(:months)&.count
    if months_count == 12
      schedule.schedule_data[:monthly_schedule_type] = "specific_day"
      schedule.schedule_data.delete(:months)
    elsif months_count
      schedule.frequency = 6
    end
  end

  private

  def determine_dom_type(field, dom_type)
    Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ? "nested_field" : dom_type
  end

  def build_component_class(required, dom_type, field)
    element_class = " #{ required ? 'required' : '' }#{ (dom_type != 'date') ? ' ' + dom_type : '' }"
    element_class += " required_closure" if field.required_for_closure && !field.required
    element_class += " section_field" if field.section_field?
    element_class
  end

  def build_field_label(field_label, required)
    required ? field_label + '<span class="required_star">*</span>'.html_safe : field_label
  end

  def determine_field_name(field_name, field)
    field_name.blank? ? field.field_name.html_safe : field_name.html_safe
  end

  def build_object_name(object_name, field)
    "#{object_name.to_s}#{ ( !field.is_default_field? ) ? '[custom_field]' : '' }".html_safe
  end

  def build_label_tag(object_name, field, pl_value_id, field_label)
    label_id = pl_value_id ? object_name + "_" + field.field_name + "_" + pl_value_id :
                               object_name + "_" + field.field_name
    label_tag(label_id, field_label.html_safe)
  end

  def build_component_by_dom_type(dom_type, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id)
    builder_method = element_builder_for_dom_type(dom_type)
    send(builder_method, label, object_name, field_name, field, field_value, element_class, workspace_id, is_edit, pl_value_id)
  end

  def element_builder_for_dom_type(dom_type)
    ELEMENT_BUILDERS.fetch(dom_type) { raise ArgumentError, "Unknown dom_type: #{dom_type}" }
  end

  def build_date_component(label, object_name, field_name, field, field_value, element_class, _workspace_id, _is_edit, _pl_value_id)
    time_field = field.date_only? ? '' : text_field(object_name, "#{field_name}_time", class: "datepair #{element_class} time_input", placeholder: 'HH:MM', value: account_date_format(field_value, 'time'))
    label + content_tag(:div, content_tag(:span, I18n.t('clear'), class: 'clear_date_time ' + ((account_date_format(field_value, "date") != '' || account_date_format(field_value, "time") != '') ? 'active' : '')) +
      text_field(object_name, "#{field_name}_date", class: "datepair #{element_class} date", placeholder: placeholder_format, value: account_date_format(field_value, "date")) +
      time_field, class: "date_time_box" )
  end

  def build_decimal_component(label, object_name, field_name, _field, field_value, element_class, _workspace_id, _is_edit, _pl_value_id)
    label + text_field(object_name, field_name, class: element_class, value: field_value)
  end

  def build_requester_component(label, object_name, _field_name, field, _field_value, _component_class, workspace_id, is_edit, _pl_value_id)
    element = content_tag(:div, label + content_tag(:div, render(partial: "/itil/schedules/autocomplete_email", locals: { field: field, url: search_autocomplete_requesters_path,
      object_name: "itil_schedule_handler_attributes_handler_data_helpdesk_ticket", department_search: department_search_enabled?, workspace_id: workspace_id})), class: 'requester-email clearfix')
    element += hidden_field(object_name, :requester_id, value: @schedule.handler_data ? @schedule.handler_data[:helpdesk_ticket][:requester_id] : nil)
    element += label_tag("", "#{add_requester_field}".html_safe, class: 'hidden') if is_edit
    element + content_tag(:div, render(partial: "/itil/schedules/cc_emails", locals: { object_name: "itil_schedule[handler_attributes][handler_data]", workspace_id: workspace_id}))
  end

  def build_email_component(label, object_name, field_name, field, field_value, element_class, _workspace_id, is_edit, _pl_value_id)
    element = label + text_field(object_name, field_name, class: element_class, value: field_value)
    element = add_cc_field_tag element, field if field.portal_cc_field? && !is_edit && controller_name.singularize != "feedback_widget"
    element += add_name_field if !is_edit and !current_user
    element
  end

  def build_text_component(label, object_name, field_name, field, field_value, element_class, _workspace_id, _is_edit, _pl_value_id)
    element_class += " effort_format" if field.field_type.eql?("default_planned_effort")
    label + text_field(object_name, field_name, class: element_class, value: field_value)
  end

  def build_paragraph_component(label, object_name, field_name, field, field_value, element_class, _workspace_id, _is_edit, _pl_value_id)
    is_mini_para = field.mini_para_field?
    element_class += ' para-mini' if is_mini_para
    element = label + text_area(object_name, field_name, class: element_class, value: field_value)
    element += content_tag(:div, content_tag(:span, field_value.length, class: 'current-count') + " / #{Import::CustomField::MAX_LENGTH_MINI_PARAGRAPH}", class: 'para-count') if is_mini_para
    element
  end

  def build_dropdown_component(label, object_name, field_name, field, field_value, element_class, _workspace_id, _is_edit, _pl_value_id)
    if %w[default_priority default_urgency default_impact default_source default_status].include?(field.field_type)
      label + select(object_name, field_name, field.html_unescaped_choices, {selected: (field_value.to_i == 0) ? field_value : field_value.to_i}, {class: element_class})
    elsif field.field_type == 'default_ticket_type'
      element = hidden_field(object_name, field_name, value: field_value)
      tt_choices = field.html_unescaped_choices
      element + label + select(object_name, field_name, tt_choices, {selected: field_value}, {class: element_class})
    else
      label + select(object_name, field_name, field.html_unescaped_choices, { include_blank: "...", selected: (field_value.to_i == 0) ? field_value : field_value.to_i}, {class: element_class})
    end
  end

  def build_dropdown_blank_component(label, object_name, field_name, field, field_value, element_class, workspace_id, _is_edit, _pl_value_id)
    if field.field_type.eql?("default_department".freeze) && department_search_enabled?
      build_department_component(label, object_name, field_name, field, field_value, element_class, workspace_id)
    elsif field.all_lookup_field?
      label + construct_lookup_field(field, object_name, field_name, element_class, field_value, field.multi_lookup_field?, workspace_id, true)
    elsif field.multi_select_field?
      label + select(object_name, field_name, field.html_unescaped_choices(@ticket),
                     { selected: field_value, include_hidden: false },
                     { class: element_class, multiple: true })
    else
      label + select(object_name, field_name, field.html_unescaped_choices(@ticket),
                     { include_blank: '...', selected: (field_value.is_a?(String) && field_value =~ /\A\d+\z/) ? field_value.to_i : field_value },
                     { class: element_class })
    end
  end

  def build_department_component(label, object_name, field_name, _field, field_value, element_class, workspace_id)
    department = WorkspaceStrategies::Scoper::Base.new(mod: :departments, workspace: Workspace.find_by(display_id: workspace_id)).call.find_by(id: field_value) if field_value.present?
    element = label + render(partial: "/itil/departments/department_scripts", locals: { department: department, id: "itil_schedule_handler_attributes_handler_data_helpdesk_ticket_department_id", workspace_id: workspace_id, is_scoped_to_workspace: true })
    element + text_field(object_name, field_name, class: element_class, value: "")
  end

  def build_nested_field_component(label, object_name, field_name, field, field_value, element_class, _workspace_id, is_edit, pl_value_id)
    label + nested_field_tag(object_name, field_name, field, {include_blank: "...", selected: field_value, pl_value_id: pl_value_id}, {class: element_class}, field_value, is_edit)
  end

  def build_hidden_component(_label, object_name, field_name, _field, field_value, _component_class, _workspace_id, _is_edit, _pl_value_id)
    hidden_field(object_name, field_name, value: field_value)
  end

  def build_content_component(_label, _object_name, _field_name, field, _field_value, _component_class, _workspace_id, _is_edit, _pl_value_id)
    CGI.unescapeHTML(field.field_options["content_details"])
  end

  def build_checkbox_component(label, object_name, field_name, field, field_value, element_class, _workspace_id, _is_edit , pl_value_id)
    check_box_html = { class: element_class }
    if pl_value_id
      id = gsub_id object_name + "_" + field_name + "_" + pl_value_id
      check_box_html[:id] = id
    end
    checkbox_component = (field.required ? (check_box_tag(%{#{object_name}[#{field_name}]}, 1, field_value.present?, { class: element_class })) :
                                                           (check_box(object_name, field_name, class: element_class, checked: (field_value.to_i == 1) ? true : false)))
    content_tag(:div, (checkbox_component + label).html_safe)
  end

  def build_html_paragraph_component(label, _object_name, field_name, field, field_value, element_class, _workspace_id, _is_edit, _pl_value_id)
    element_class += " required_redactor" if field.required
    label + text_area("itil_schedule[handler_attributes]", field_name, class: element_class, value: field_value)
  end

  def construct_schedule_section_fields(form_builder, field, ticket_hash, _required, schedule)
    section_container = ""
    field.picklist_values.includes(section: [section_fields: [:base_field]]).each do |picklist|
      next if picklist.section.blank?

      section_components = build_section_components(form_builder, field, ticket_hash, schedule, picklist)
      section_container += build_section_container(picklist, section_components)
    end
    section_container
  end

  def build_section_components(form_builder, field, ticket_hash, schedule, picklist)
    section_components = ""
    picklist.section_ticket_fields.each do |section_tkt_field|
      section_field_value = determine_section_field_value(field, section_tkt_field, ticket_hash, schedule)
      field_label = section_tkt_field.label.html_safe

      next unless should_include_section_field?(section_tkt_field)

      section_components += build_section_ticket_component(form_builder, section_tkt_field, field_label, section_field_value, picklist, schedule)
    end
    section_components
  end

  def determine_section_field_value(field, section_tkt_field, ticket_hash, schedule)
    if field.is_default_field?
      default_ticket_field(section_tkt_field, ticket_hash, schedule)
    elsif ticket_hash && ticket_hash[:custom_field]
      custom_ticket_field(section_tkt_field, ticket_hash)
    else
      nil
    end
  end

  def should_include_section_field?(section_tkt_field)
    section_tkt_field.field_options.stringify_keys! if section_tkt_field.field_options

    if section_tkt_field.field_type.eql?("custom_content")
      section_tkt_field.field_options&.[]("visible_to_agents")
    else
      true
    end
  end

  def build_section_ticket_component(form_builder, section_tkt_field, field_label, section_field_value, picklist, schedule)
    construct_schedule_ticket_component(
      form_builder,
      schedule,
      "itil_schedule[handler_attributes][handler_data][helpdesk_ticket]",
      section_tkt_field,
      field_label,
      section_tkt_field.dom_type,
      section_tkt_field.required,
      section_field_value,
      "",
      false,
      false,
      picklist.id.to_s
    )
  end

  def build_section_container(picklist, section_components)
    text_area_tag(
      "",
      content_tag(:ul, section_components.html_safe.gsub("</textarea>", "&lt/textarea&gt"), class: "ticket_section"),
      id: "picklist_section_#{picklist.id}",
      disabled: true,
      class: "hide"
    )
  end

  def ci_fields
    ci_hash = @schedule.handler_data[:helpdesk_ticket][:cmdb_requests_attributes] if @schedule.handler_data
    fields = "<li class='add_ci'>"
      fields << hidden_field("itil_schedule[handler_attributes][handler_data][helpdesk_ticket][cmdb_requests_attributes]",
        :item_ids, id: "scheduler_ci", value: ci_hash ? ci_hash[:item_ids] : nil  )
      fields << render(partial: "itil/schedules/list_cmdb_items")
      fields << "</li>"
      fields.html_safe
  end

  def default_ticket_field(field, ticket_data_hash, schedule)
    case field.field_type
    when "default_department"
      handle_default_department_field(ticket_data_hash)
    when "default_description"
      schedule.handler.description_html
    when "default_source"
      TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
    when "default_ticket_type"
      handle_default_ticket_type_field(ticket_data_hash)
    when "default_category"
      handle_default_category_field(field, ticket_data_hash)
    when "default_planned_start_date", "default_planned_end_date"
      handle_default_planned_date_field(field, ticket_data_hash)
    else
      ticket_data_hash ? ticket_data_hash[field.field_name] : nil
    end
  end

  def handle_default_department_field(ticket_data_hash)
    (ticket_data_hash && ticket_data_hash[:department_id].present?) ? ticket_data_hash[:department_id].to_i : nil
  end

  def handle_default_ticket_type_field(ticket_data_hash)
    (ticket_data_hash && ticket_data_hash[:ticket_type].present?) ? ticket_data_hash[:ticket_type] : "Incident"
  end

  def handle_default_category_field(field, ticket_data_hash)
    return nil unless ticket_data_hash

    field_value = {}
    field.nested_levels.each do |ff|
      field_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = ticket_data_hash[ff[:name]]
    end
    field_value[:category_val] = ticket_data_hash[field.field_name]
    field_value
  end

  def handle_default_planned_date_field(field, ticket_data_hash)
    return nil unless ticket_data_hash

    date_value = ticket_data_hash[field.field_name + "_date"]
    return nil unless date_value

    "#{date_value} #{ticket_data_hash[field.field_name + "_time"]}".to_datetime
  end

  def custom_ticket_field(field, ticket_data_hash)
    case field.field_type
    when "nested_field"
      handle_custom_nested_field(field, ticket_data_hash)
    when "custom_date"
      handle_custom_date_field(field, ticket_data_hash)
    else
      handle_custom_default_field(field, ticket_data_hash)
    end
  end

  def handle_custom_nested_field(field, ticket_data_hash)
    field_value = {}
    field.nested_levels.each do |ff|
      field_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = ticket_data_hash[:custom_field][ff[:name]]
    end
    field_value[:category_val] = ticket_data_hash[:custom_field][field.field_name]
    field_value
  end

  def handle_custom_date_field(field, ticket_data_hash)
    date_value = ticket_data_hash[:custom_field][field.field_name + "_date"]
    return nil unless date_value

    if field.date_only?
      date_value.to_date
    else
      "#{date_value} #{ticket_data_hash[:custom_field][field.field_name + "_time"]}".to_datetime
    end
  end

  def handle_custom_default_field(field, ticket_data_hash)
    if field.all_lookup_field?
      handle_custom_lookup_field(field, ticket_data_hash)
    else
      ticket_data_hash[:custom_field][field.field_name]
    end
  end

  def handle_custom_lookup_field(field, ticket_data_hash)
    multi_drop = field.multi_lookup_field?
    data = ticket_data_hash[:custom_field][field.field_name]
    data = data.split(',') if multi_drop && data
    lookup_field_values(field, data, multi_drop) if field && data.present?
  end
  # rubocop:enable Rails/HelperInstanceVariable, Rails/OutputSafety, Cop/CopDisableFinder
end
