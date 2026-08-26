module AutomationControllerMethods
  include Integrations::IntegrationHelper
  include Itil::ChangeVaControllerMethods
  include DepartmentUtil
  include Va::AutomationHelper
  include FormatDates
  include DateTimeFormatter

  @@line_separator = "-----------------------"

  def index
    @va_rules = all_scoper
    @va_rules
  end

  def new
    @va_rule.match_type = :all
  end

  def create
    @va_rule.action_data = params[:action_data].blank? ? [] : (ActiveSupport::JSON.decode params[:action_data])
    @va_rule.match_type ||= :all
    set_task_params @va_rule.action_data if @va_rule.action_data
    set_nested_fields_data @va_rule.action_data if @va_rule.action_data
    set_task_custom_fields @va_rule.action_data
    if @va_rule.save
      flash[:notice] = t(:'flash.general.create.success', :human_name => human_name)
      flash[:highlight] = dom_id(@va_rule)
      redirect_back_or_default redirect_url
    else
      load_config
      edit_data
      render :action => 'new'
    end
  end

  def edit
    edit_data
  end

  def update
    @va_rule.action_data = params[:action_data].blank? ? [] : (ActiveSupport::JSON.decode params[:action_data])
    set_task_params @va_rule.action_data
    set_nested_fields_data @va_rule.action_data
    set_task_custom_fields @va_rule.action_data
    if @va_rule.update(params[:va_rule])
      flash[:notice] = t(:'flash.general.update.success', :human_name => human_name)
      flash[:highlight] = dom_id(@va_rule)
      redirect_back_or_default redirect_url
    else
      load_config
      edit_data
      render :action => 'edit'
    end
  end

  def clone_rule
    edit_data
    @va_rule.name = "%s #{@va_rule.name}" % t('dispatch.copy_of')
  end

  protected

  def reorder_scoper
    scoper
  end

  def reorder_redirect_url
    redirect_url
  end

  def load_object
    @va_rule = all_scoper.find(params[:id])
    @obj = @va_rule #Destroy of model-controller-methods needs @obj
  end

  def edit_data(obj = @va_rule)
    format_task_custom_fields(obj.action_data)
    @action_input = ActiveSupport::JSON.encode obj.action_data
  end

  def set_nested_fields_data(data)
    data.each do |f|
      f['nested_rules'] = (ActiveSupport::JSON.decode f['nested_rules'].gsub(/\\/, '\&\&')).map { |a| a.symbolize_keys! } if f['nested_rules']
      f.symbolize_keys!
    end
  end

  def set_task_params(action_data)
    action_data.each { |data| data.merge!(data.delete(data['identity'])) if data['name'].eql?('add_task') }
  end

  def set_task_custom_fields(data)
    data.each do |f|
      next unless f[:name].eql?('add_task')
      f[:custom_field] = f.select { |key, _value| key.to_s.starts_with?('cf_') }
      f[:custom_field] = f[:custom_field].keys.grep(/(_date$)/).each_with_object(f[:custom_field]) do |datefield, result|
        key = datefield.match(/(.+)_date$/)[1]
        date = result[datefield].is_a?(Array) ? result[datefield][0] : result.delete(datefield)
        time = result[datefield].is_a?(Array) ? result.delete(datefield)[1] : ''
        result[key.to_sym] = parse_date(date, time)
      end
      f.reject! { |key, _value| key.to_s.starts_with?('cf_') }
    end
  end

  def format_task_custom_fields(filter_data)
    return if filter_data.nil?
    filter_data.each do |action|
      next unless action[:name].eql?('add_task')
      action[:custom_field].each do |key, value|
        action[:custom_field][key] = [account_date_format(Date.parse(value), 'date'), account_date_format(Time.parse(value), 'time')] if (value =~ CommonConstants::DATE_TIME_REGEX) == 0
      end
    end
  end

  def account_date_format(value, type)
    return "" if value.nil?
    return formated_date(value, { format: :short_account_date, include_year: true }) if type.eql? 'date'
    value.strftime("%H:%M")
  end

  def get_event_performer
    [[-2, t('admin.observer_rules.event_performer')]]
  end

  def load_config
    @watcher_agents = WorkspaceStrategies::Helpers::AutomationMethods.fetch('agents_data').collect { |au| [au.id, au.name] }
    @agents = [[0, t('admin.observer_rules.assigned_agent')]]
    @agents.concat get_event_performer
    @agents.concat [['', t('none')]] + @watcher_agents
    
    @groups = [[0, t('admin.observer_rules.assigned_group')], ['', t('none')]]
    ws = Workspace.current.global_workspace? ? nil : Workspace.current
    @groups.concat WorkspaceStrategies::Scoper::Base.new(mod: :groups, workspace: ws).call.exclude_archived_ws.order(:name).select("id, name").collect { |g| [g.id, g.name] }

    @ticket_types = Workspace.ticket_types(Workspace.current).collect { |c| [ c.value, c.value ] }
    @ticket_statuses = Helpdesk::TicketStatus.status_names(Account.current)
    @ticket_priorities = TicketConstants.priority_list.sort

    # IMPORTANT - If an action requires a privilege to be executed, then add it
    # in ACTION_PRIVILEGE in Va::Action class
    action_hash = automation_actions @watcher_agents
    append_integration_actions action_hash
    action_hash = action_hash.select{ |action| !action.nil? && action.fetch(:condition, true) }
    add_custom_actions action_hash
    add_multiselect_actions(action_hash)
    add_lookup_actions(action_hash)
    @action_defs = ActiveSupport::JSON.encode action_hash
  end

  def automations_controller?
    controller_name == "scenario_automations"
  end

  def va_rules_controller?
    controller_name == "va_rules"
  end

  def supervisor_rules_controller?
    controller_name == "supervisor_rules"
  end

  def observer_rules_controller?
    controller_name == "observer_rules"
  end

  def multi_timezone_account?
    current_account.features?(:multi_timezone)
  end

  def multi_language_account?
    current_account.features?(:multi_language)
  end

  def add_custom_actions action_hash
    special_case = [['', t('none')]]
    custom_fields.each do |field|
      action_hash.push({
        id: field.id,
        name: field.name,
        field_type: field.field_type,
        value: t('set_field_label_as', custom_field_name: field.label),
        domtype: dom_type(field),
        choices: (field.field_type == "nested_field") ? (field.nested_choices_with_special_case special_case) : 
          special_case + field.ws_picklist_values.collect { |c| [c.value, c.value ] },
        action: "set_custom_field",
        handler: dom_type(field),
        nested_fields: nested_fields(field),
        unique_action: true,
        is_mini_para: field.mini_para_field?
      })
    end
  end

  def nested_fields ticket_field
    nestedfields = { :subcategory => "", :items => "" }
    if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(ticket_field.field_type)
      ticket_field.nested_ticket_fields.each do |field|
        nestedfields[(field.level == 2) ? :subcategory : :items] = { :name => field.field_name, :label => field.label }
      end
    end
    nestedfields
  end

  # For handling json escape inside hash data
  def escape_html_entities_in_json
    ActiveSupport::JSON::Encoding.escape_html_entities_in_json = true
  end

  def add_category_action
    c_field = Workspace.current.ticket_fields.category_field
    special_case = [['', t('none')]]
    { :id => c_field.id, :name => c_field.name, :field_type => c_field.field_type, :value => t('set_field_label_as', :custom_field_name => c_field.label),
      :domtype => "nested_field", :choices => c_field.nested_choices_with_special_case(special_case), :action => "set_custom_field",
      :handler => "dropdown", :nested_fields => nested_fields(c_field), :unique_action => true }
  end

  def add_urgency_action
    { name: "urgency", value: t('set_field_label_as', custom_field_name: Helpdesk::TicketField.customised_labels_for_default_fields[:urgency]), domtype: "dropdown",
         choices: TicketConstants.urgency_list_array, unique_action: true }
  end

  def add_impact_action
    { name: "impact", value: t('set_field_label_as', custom_field_name: Helpdesk::TicketField.customised_labels_for_default_fields[:impact]), domtype: "dropdown",
         choices: TicketConstants.impact_list_array, unique_action: true }
  end

  def approvers_choices
    [
      [Va::Action::DEPARTMENT_HEAD,msp_content_change("itil.departments.department_head")],
      [Va::Action::REPORTING_MANAGER,t("user.reporting_manager")]
      ].concat(@watcher_agents)
  end

  def automation_actions watcher_agents
    ticket_fields_custom_label = Helpdesk::TicketField.customised_labels_for_default_fields
    [
      { :name => -1, :value => t('click_to_select_action') },
      { name: 'priority', value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:priority]), domtype: 'dropdown',
        choices: TicketConstants.priority_list.sort, unique_action: true },
        (add_urgency_action if (automations_controller? && current_account.urgency_impact_present?)),
        (add_impact_action if (automations_controller? && current_account.urgency_impact_present?)),
      WorkspaceStrategies::Helpers::AutomationMethods.fetch('ticket_type_action'),
      { name: 'status', value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:status]), domtype: 'dropdown',
        choices: @ticket_statuses,
        unique_action: true },
        (add_category_action if current_account.features_included?(:default_category)),
      { name: "department_id", value: msp_content_change('dispatch.set_department'),
        domtype: "dropdown", unique_action: true,
        condition: WorkspaceStrategies::Helpers::AutomationMethods.fetch('show_department_action?')}.merge(dep_hash(action_department_ids)),
      { :name => -1, :value => @@line_separator },
      add_comment_config,
      { :name => "add_tag", :value => t('add_tags'), :domtype => 'text' },
      { :name => "add_a_cc", :value => t('add_a_cc'), :domtype => 'single_email',
        :condition => va_rules_controller? },
      { :name => "add_watcher", :value => t('dispatch.add_watcher'), :domtype => 'multiple_select',
        :choices => watcher_agents, :unique_action => true },
      { name: 'add_task', value: t('dispatch.add_task'), domtype: 'task', fields: task_fields('ticket'), condition: ( automations_controller? ? current_user.privilege?(:manage_ticket_tasks) : can_add_ws_actions? ) },
      ({:name => "send_approval_mail", :value => t('dispatch.send_approval_mail') , :domtype => "multiple_select",
        :choices => approvers_choices, :unique_action => true, :place_holder => t('dispatch.approval_mail_placeholder'), 
        :approval_types => approval_choices } if (va_rules_controller? || observer_rules_controller?)),
      { :name => "trigger_webhook", :value => t('trigger_webhook'), :domtype => 'webhook',
        :unique_action => true,
        :condition => (va_rules_controller? || observer_rules_controller?) },
      { :name => -1, :value => @@line_separator },
      { :name => "responder_id", :value => t('ticket.assign_to_agent'),
        domtype: 'dropdown', choices: @agents[1..-1], unique_action: true, condition: can_add_ws_actions? },
      { :name => "group_id", :value => t('email_configs.info9'), :domtype => 'dropdown',
        choices: @groups[1..-1], unique_action: true },
      { :name => -1, :value => @@line_separator },
      { :name => "send_email_to_group", :value => t('send_email_to_group'),
        domtype: 'email_select', choices: @groups - [@groups[1]], condition: can_add_ws_actions? },
      { :name => "send_email_to_agent", :value => t('send_email_to_agent'),
        :domtype => 'email_select',
        :choices => get_event_performer.empty? ? @agents-[@agents[1]] : @agents-[@agents[2]] },
      { name: "send_email_to_requester", value: CustomTranslate.by_strategy('send_email_to_requester'),
        domtype: 'email' },
      { :name => -1, :value => @@line_separator },
      { :name => "delete_ticket", :value => t('delete_the_ticket'), :unique_action => true },
      { :name => "mark_as_spam", :value => t('mark_as_spam'), :unique_action => true },
      { :name => "skip_notification", :value => t('dispatch.skip_notifications'),
        :condition => va_rules_controller? },
      { :name => -1, :value => @@line_separator }
    ].compact
  end

  def add_comment_config
    cfg = {
      name: 'add_comment',
      value: t('add_note'),
      domtype: 'comment',
      condition: automations_controller?,
    }
    flag_enabled = Account.current.er_sv_add_note? || Account.current.er_wf_qw_msp?
    flag_enabled && supervisor_rules_controller? && cfg.merge!(unique_action: true, condition: true)
    cfg
  end

  def task_fields(module_name)
    task_form = Account.current.send("#{module_name}_task_form")
    fields = task_form.active_fields.select { |f| f.name != 'status' && f.name != 'workspace_id' }
    default_fields = task_default_fields
    fields_hash = fields.each_with_object([]) do |field, f_hash|
      next if field.name.in?(PlanningConcern::WLM_FIELDS)
    f_hash.push({
       name: field.default ? default_fields[field.name.to_sym][:name] : field.name,
       label: field.translated_label,
       field_type: field.field_type,
       default: field.default,
       required: field.required_for_create,
       choices: field.default ? default_fields[field.name.to_sym][:choices] : (field.field_type.eql?(:custom_dropdown) ? [[0, "..."]] + field.choices.map { |ch| [ch.id.to_i, ch.translated_value] } : nil),
       date_only: field.date_only?
     })
    end
    return fields_hash if Workspace.single_workspace_mode

    ws_field = WorkspaceStrategies::Helpers::AutomationMethods.fetch('task_action_workspace_field')
    ws_field + fields_hash
  end

  def task_default_fields
    groups = Account.current.groups_from_cache.sort_by(&:name).collect { |g| [g.id, g.name] }
    @default_fields ||= { group_id: { name: 'group_belongs', choices: [["", "..."]] + groups },
      owner_id: { name: 'assign_to', choices: [[0, "..."]] + @watcher_agents },
      due_date: { name: 'due_in', choices: Helpdesk::SlaDetail::RESOLUTIONTIME_OPTIONS_FOR_SELECT },
      notify_before: { name: 'notify_before', choices: Itil::ItTask::NOTIFY_TIME_OPTIONS_FOR_SELECT },
      description: { name: 'note', choices: nil },
      title: { name: 'title', choices: nil } }
  end

  def filter_department_ids
    unless !department_search_enabled? or @va_rule.blank? or @va_rule.filter_data.blank?
      arr = []
      if @va_rule.rule_type == Va::Config::CHANGE_VA_RULE
        @va_rule.filter_data.collect { |f| arr.push(f[:value]) if f[:name].eql?("department_id".freeze)}
      else
        @va_rule.filter_data[:conditions].collect { |f| arr.push(f[:value]) if f[:name].eql?("department_id".freeze)}
      end
      arr
    end
  end

  def action_department_ids
    unless !department_search_enabled? or @va_rule.blank? or @va_rule.action_data.blank?
      arr = []
      @va_rule.action_data.detect { |f| arr.push(f[:value]) if f[:name].eql?("department_id".freeze)}
      arr
    end
  end

  def custom_fields
    @custom_fields ||= Workspace.current.active_ticket_fields_from_cache.select { |f| !f.is_default_field? && %w(custom_content custom_date custom_multi_lookup custom_lookup custom_multi_select_dropdown).exclude?(f.field_type) }
  end

  def dom_type(field)
    if field.nested_field?
      'nested_field'
    elsif field.non_filterable_field?
      field.dom_type
    elsif field.global_field?
      field.dom_type
    else
      field.flexifield_def_entry.flexifield_coltype
    end
  end

  def can_add_ws_actions?
    !Workspace.current.global_workspace?
  end

  def can_add_ws_condition?
    supervisor_rules_controller? && Workspace.current.global_workspace?
  end

  def set_approval_type_parameters
    send_approval_action = @va_rule.action_data.find {|x| x[:name].eql?('send_approval_mail')}
    return if send_approval_action.nil?
    approval_type = @va_rule.action_data.find {|x| x[:name].eql?('send_approval_mail')}.delete(:approval_type)
    @va_rule.action_data << {:name => 'approval_type', :value => approval_type } if send_approval_action[:value].size > 1
  end

end
