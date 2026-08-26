# frozen_string_literal: true
module ApiFormFieldMethods
  DIGIT_PREFIX = 'cd_'

  def field_display_name # used in api v2
    is_default_field? ? name : name.split('_')[0..-2].join('_')
  end

  def api_nested_choice_values # used in api v2
    category_field? ? account.shared_picklist_value_from_cache : safe_send("#{module_name}_picklist_value_from_cache")
  end

  def api_nested_choice_display_id # used in Business Objects
    if self.class.name.include? 'Ticket'
      picklist_vals = (category_field? ? account.category_field_choices([:sub_picklist_values]) : level1_choices)
    else
      picklist_vals = category_field? ? account.category_picklist_values.includes(:sub_picklist_values) : picklist_values.includes(:sub_picklist_values)
    end
    picklist_vals.collect do |c| { id: c.display_id, value: CGI.unescapeHTML(Helpdesk::HtmlSanitizer.clean(CGI.unescapeHTML(c.value))),
       nested_options: c.sub_picklist_values.collect do |c| { id: c.display_id, value: CGI.unescapeHTML(Helpdesk::HtmlSanitizer.clean(CGI.unescapeHTML(c.value))),
        nested_options: c.item_picklist_values.collect { |c| { id: c.display_id, value: CGI.unescapeHTML(Helpdesk::HtmlSanitizer.clean(CGI.unescapeHTML(c.value))) } } } end } end
  end

  def nested_catalog_picklist_value
    level2 = fields.first
    level3 = level2.fields.first
    choices.collect do |c| { id: c.id, value: c.value,
      nested_options: sub_picklist_values(level2, c.dependent_ids[:choice]).collect do |sub_c| { id: sub_c.id, value: sub_c.value,
      nested_options: sub_picklist_values(level3, sub_c.dependent_ids[:choice]).collect  { |i_c| { id: i_c.id, value: i_c.value } } } end }
    end
  end

  def format_api_name(name_str, range_start, range_end) # used for api v2
    # split with both _ and - as multi type fields are having - in the name
    splitted_name = name_str.split(/[\s_-]/).values_at(range_start..range_end)
    return name_str if splitted_name.size.zero?
    formatted_name = splitted_name.join('_')
    return formatted_name if (formatted_name =~ /^[0-9]/).nil? # if formatted_name doesn't start with a number
    DIGIT_PREFIX + formatted_name
  end

  def location_tree_choice(hash_arg)
    array_arg = []
    hash_arg.each do |key, val|
      this_node = {
          id: key.id,
          name: key.name,
          depth: key.depth,
          child: location_tree_choice(val)
      }
      array_arg << this_node
    end
    array_arg
  end

  def fetch_workspace_choices # this is used in mobile/itil_helper.rb - need to move it there.
    Workspace.dropdown_choices_by_privilege(:create_changes, false, true).map { |x| { id: x[1], logo_id: x[2]["data-logo-id"], name: x[0], workspace_logo: x[2]["data-logo-url"] } }
  end

  def populate_configuration?
    return true unless respond_to?(:workspace_field?) && workspace_field?
    Account.current.workspaces_from_cache.length > Workspace::SINGLE_WORKSPACE_LENGTH
  end

  private

  def handle_planning_field
    workload_config = Account.current.get_wlm_config[:enabled] || Account.current.configs.find_by(config_type: ::Config::TYPES[:workload_management])&.config&.dig(:enabled)
    return if (workload_config && active_state?) || (!workload_config && inactive_state?)

    errors.add(:base, I18n.t('ticket_fields.workload_field_sync_error'))
  end

  def active_state?
    respond_to?(:active) ? active == true : state == self.class::FIELD_STATES[:active]
  end

  def inactive_state?
    respond_to?(:active) ? active == false : state == self.class::FIELD_STATES[:inactive]
  end
end
