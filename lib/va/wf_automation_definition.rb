# frozen_string_literal: true

require 'set'

module Va::WfAutomationDefinition

  include Itil::ChangeVaControllerMethods
  include Integrations::IntegrationHelper
  include Cmdb::AssetAutomationDefinition
  include Va::TaskWfAutomationDefinition
  include Va::Constants
  include AccountConstants
  include HttpProxyMethods
  include LookupFields::HandlerMethods
  include Itil::BusinessObject::LegoUtil
  include FormatDates
  include LookupDataHelperMethods
  include Va::WorkflowStrategyHelperMethods
  include Va::ItamEntitiesDefinitionHelper
  include Ticket::ItamLookupFieldsLoader
  include Va::ItamEntitiesDefinitionHelper
  include Itil::BusinessObject::BoConstants
  include Itil::BusinessObject::Fields

  LINE_SEPARATOR = "<hr/>"
  NESTED_EVENTS_SEPERATION = [:nested_rules, :nested_rule, :from_nested_rules, :to_nested_rules]
  CHILD_REJECT_ACTION = %I(send_approval_mail add_watcher share_ticket_with skip_notification trigger_webhook add_note send_email_to responder_id)
  MULTI_SELECT_MODULES = [:ticket, :change]
  AUTH_TYPES = { 1 => 'api_key', 2 => 'basic_auth', 3 => 'no_auth'}
  MULTISELECT_ACTION_NAMES = {add: :append, remove: :remove}
  MS_MODULE_COL = {ticket: :prefered_ff_col , change: :column_name }
  EXCLUDED_FIELD_TYPES = %w(custom_date custom_content)
  CUSTOM_FIELD_FOR_COL_NAME = %w[custom_multi_select_dropdown custom_lookup custom_multi_lookup]
  MULTI_SELECT_FIELDS = CUSTOM_FIELD_FOR_COL_NAME.reject { |type| type == 'custom_lookup' }.freeze
  PERMITTED_EVALUATE_ON = %w[ticket problem change release requested_for requester]
  BLANK_VALUE = "--".freeze

  # Field meta structure constants
  SR_CUSTOM_FIELDS = 'sr_custom_fields'
  REQUESTED_FOR = 'requested_for'
  CUSTOM_FIELDS = 'custom_fields'
  CUSTOM_OBJECT = 'custom_object'
  RESPONDER_ID = 'responder_id'
  OWNER_ID = 'owner_id'
  DEPARTMENT_ID = 'department_id'
  WF_DEPARTMENT_HEAD = 'wf_department_head'
  WF_REPORTING_MANAGER = 'wf_reporting_manager'
  GROUP_ID = 'group_id'
  ALL_USER = 'all_user'

  # Lookup field meta keys
  ASSET = 'asset'
  REQUESTER = 'requester'
  AGENT = 'agent'
  DEPARTMENT = 'department'
  SERVICE_ITEM = 'service_item'
  GROUP = 'group'
  CAB = 'cab'
  LOCATION = 'location'

  # Common field configurations to reduce duplication
  COMMON_FIELD_CONFIGS = {
    status: {
      domtype: :dropdown,
      operatortype: :multi_select_choicelist
    },
    priority: {
      domtype: :dropdown,
      operatortype: :multi_select_choicelist
    },
    auto_complete: {
      type: FIELD_TYPES[:auto_complete],
      domtype: :auto_complete,
      operatortype: :multi_select_object_id
    },
    text: {
      domtype: :text,
      operatortype: :text
    }
  }.freeze

  private

  # Update EVENT_LABELS constant in lib/activities_log/transformers/modules/event_nodes_transformer.rb
  # if any values updated here
  def ticket_events_def
      events = [
        [:ticket_action, :ticket, :dropdown, [ [:create, t('ticket.raised')], [:update, t('ticket.updated')], [:delete, t('ticket.deleted')],
                           [:marked_spam, t('ticket.marked_spam')] ], 1]
      ]

      events.concat(ticket_type_events)
      events.concat([
        fetch_config('ticket_event_data', :requested_item_added, options: { catalog_items: catalog_items }),
        fetch_config('ticket_event_data', :requested_item_field),
        *fetch_config('stage_change_event_config', [[:requested_item_stage, :requested_item_stage, :dropdown, [any].concat(Catalog::RequestedItem.all_stage_labels_by_name.to_a), 2]]),
        workflow_workspace_data[:event],
        non_global_wf_data[:event],
        [ -1, :line_separator, nil, nil, nil],
        [:priority, ticket_fields_custom_label[:priority], :dropdown, [any].concat(ticket_priorities), 2],
        fetch_config('ticket_event_data', :any_requested_item_added)])

    events.concat(associated_ci_events_def) if Account.current.ham_enabled?

      if Account.current.urgency_impact_present?
        events.concat([[:impact, ticket_fields_custom_label[:impact], :dropdown, [any].concat(ticket_impacts), 2],
                   [:urgency, ticket_fields_custom_label[:urgency], :dropdown, [any].concat(ticket_urgencies), 2]])
      end
      events.push([:acknowledged_by_id, :acknowledged, :label, nil, 0]) if Account.current.oncall_scheduling_enabled?
      events.concat([
        fetch_config('ticket_event_data', :ticket_type, options: { ticket_types: ticket_types }),
        [:status, ticket_fields_custom_label[:status], :dropdown, [any_status].concat(ticket_statuses), 2],
        [:source, ticket_fields_custom_label[:source], :dropdown, [any_source].concat(ticket_sources) , 2],
        fetch_config('ticket_event_data', :approval_status, options: { approval_options: approval_options, any: any }),
        [:due_by, :due_date, :label, nil, 0],
        [:time_sheet_action, :time_entry, :dropdown, [ [:added, t('ticket.new_time_entry')], [:updated, t('ticket.updated_time_entry')] ], 1],
        [ -1, :line_separator, nil, nil, nil],
        add_category_event,
        fetch_config('agent_group', [:group_id, :group, :dropdown, [ any_group, none].concat(groups), 2]),
        [:responder_id, :agent, :dropdown, [any, none].concat(workspace_agents), 2],
        [ -1, :line_separator, nil, nil, nil],
        [:note_type, :note_type, :label, [ any, [:public, t('ticket.public_note')], [:private, t('ticket.private_note')] ], 1],
        [:reply_sent, :reply, :label, nil, 0],
        [:only_reply_sent, :only_reply, :label, nil, 0],
        child_ticket_event,
        [:customer_feedback, :customer_feedback_rating, :dropdown, [any].concat(Survey.survey_names), 1, {valuelabel: t('event.rating')}]
      ])
      events.push(fetch_config('department_event_options', department_list_choices: department_list, any: any, none: none ))
      events.reject(&:blank?)
  end

  def ticket_system_events_def
    [
      {
        name: :email_delivery_failed,
        domtype: :label,
        choices: nil,
        type: 0
      },
      {
        name: :fr_response_sla_violated,
        domtype: :label,
        choices: nil,
        type: 0
      },
      {
        name: :sla_violated,
        domtype: :label,
        choices: nil,
        type: 0
      }
    ]
  end

  def application_user_system_events_def
    []
  end

  def ticket_type_events
    events = [
      [:incident, :incident, :dropdown,
        [[:create, t('ticket.raised')], [:update, t('ticket.updated')], [:delete, t('ticket.deleted')], [:marked_spam, t('ticket.marked_spam')]], 1],
      [:service_request, :service_request, :dropdown,
        [[:create, t('ticket.raised')], [:update, t('ticket.updated')], [:delete, t('ticket.deleted')], [:marked_spam, t('ticket.marked_spam')]], 1]
    ]

    mi_type = Account.current.ticket_types_from_cache.detect { |type| type[:value] == TicketConstants::MAJOR_INCIDENT }
    events << [:major_incident, :major_incident, :dropdown,
      [[:create, t('ticket.raised')], [:update, t('ticket.updated')], [:delete, t('ticket.deleted')], [:marked_spam, t('ticket.marked_spam')]], 1] if mi_type.present?

    types = Workspace.current.ticket_types_from_cache.reject { |type| type.value == TicketConstants::ALERT }
    types.each_with_object([]) do |type, out|
      next if !fetch_config('supported_ticket_type?', type.value) # in msp release1, we're supporting only incident type, blocking other types like service request.

      type_key = type.value.parameterize('_').to_sym

      out << [type_key, type_key, :dropdown,
        [[:create, t('ticket.raised')], [:update, t('ticket.updated')], [:delete, t('ticket.deleted')], [:marked_spam, t('ticket.marked_spam')]], 1]
    end
  end

  # Update get_ticket_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def ticket_filters_def filter_hash
    filter_hash[:ticket] = [
        { name: :from_email, value: t('from_email'), domtype: :autocomplete,
          data_url: search_autocomplete_requesters_path, operatortype: :email },
        { name: :to_emails, value: t('to_email'), domtype: :autocomplete,
          data_url: search_autocomplete_requesters_path, operatortype: :email },
        { name: :ticket_cc, value: t('ticket_cc'), domtype: :text,
          operatortype: :email },
        fetch_config('ticket_filter_data', :workspace_id, options: { workspace_choices: workspace_choices, any: any }),
        { name: :subject, value: t('ticket.subject'), domtype: :text, operatortype: :text },
        { name: :description, value: t('description'), domtype: :paragraph, operatortype: :text},
        { name: :subject_or_description, value:  t('subject_or_description'), domtype: :text, operatortype: :text},
        { name: :all_attachments, value: t('admin.workflow.attachments'), domtype: :text, operatortype: :association_list_array },
        { name: :priority, value: ticket_fields_custom_label[:priority] , domtype: :dropdown,
          choices: ticket_priorities, operatortype: :multi_select_choicelist }
      ]
      filter_hash[:ticket].concat([{ name: :due_by, value: t('ticket.due_by'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time }])
      if Account.current.urgency_impact_present?
        filter_hash[:ticket].concat([{ name: :impact, value: ticket_fields_custom_label[:impact], domtype: :dropdown, choices: ticket_impacts, operatortype: :multi_select_choicelist },
                           { name: :urgency, value: ticket_fields_custom_label[:urgency], domtype: :dropdown, choices: ticket_urgencies, operatortype: :multi_select_choicelist }])
      end
      filter_hash[:ticket].concat([fetch_config('ticket_filter_data', :ticket_type, options: { ticket_types: ticket_types }),
        { name: :status, value: ticket_fields_custom_label[:status], domtype: :dropdown,
          choices: ticket_statuses, operatortype: :multi_select_choicelist },
         add_category_filter,
        { name: :source, value: ticket_fields_custom_label[:source], domtype: :dropdown,
          choices: ticket_sources, operatortype: :multi_select_choicelist },
        { name: :created_at, value: t('ticket.created_during.title'), domtype: :business_hours_dropdown,
          operatortype: :date_time, choices: Va::Config.created_during_names_by_key, business_hours_choices: business_hours_for_account },
        fetch_config('department_filter_options', department_list), # check if it shld be text or dropdown
        fetch_config('agent_group', name: :group_id, value: CustomTranslate.by_strategy('ticket.group'), domtype: :dropdown,
          operatortype: :multi_select_object_id, choices: [none].concat(groups)),
        { name: :responder_id, value: I18n.t('ticket.agent'), domtype: :dropdown,
          operatortype: :multi_select_object_id, choices: [['', t('none')]].concat(workspace_agents) },
        fetch_config('ticket_filter_data', :service_request_cost),
        fetch_config('ticket_filter_data', :approval_status, options: { approval_options: approval_options }),
        fetch_config('ticket_filter_data', :requested_catalog_items),
        fetch_config('ticket_filter_data', :requested_catalog_categories),
        { name: :last_interaction, value: I18n.t('last_interaction'), domtype: :text,
          operatortype: :text},
        fetch_config('ticket_filter_data', :wf_department_head, options: { none: none }),
        { name: :wf_reporting_manager, value: I18n.t('user.reporting_manager'), domtype: :dropdown, choices: [none, [-1, t('admin.workflow.type_to_search_users')]],
         operatortype: :multi_select_choicelist},
        { name: :tag_names, value: I18n.t('ticket_fields.fields.tags'), domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, choices: [], data_url: url_generator('/search/autocomplete/tags') },
        { name: :wf_requester_responded_at, value: CustomTranslate.by_strategy('ticket.requester_responded_at'), domtype: :number, operatortype: :hours },
        { name: :wf_agent_responded_at, value: I18n.t('ticket.agent_responded_at'), domtype: :number, operatortype: :hours }
      ])

    filter_hash[:ticket] << fetch_config('ticket_filter_data', :freddy_suggestion) if Account.current.features_included?(:predictive_intelligence)

    filter_hash[:ticket] = filter_hash[:ticket].select{ |filter| filter.fetch(:condition, true) unless filter.nil? }

    if Account.current.oncall_scheduling_enabled?
      filter_hash[:ticket].concat([{ name: :acknowledged, value: t('ticket.oncall.acknowledgement'), domtype: :text, operatortype: :action, effective_domtype: :text }])
      # [].concat(agents) as _workflow.html.erb modifies the @agents var and adds the 'any' option to it which we don't need
      filter_hash[:ticket].concat([{ name: :acknowledged_by_id, value: t('ticket.oncall.ack_by'), domtype: :dropdown, choices: [].concat(agents), operatortype: :multi_select_object_id }])
    end

    filter_hash[:ticket].push *add_ticket_state_filters
    filter_hash[:ticket].concat(common_filters)
    if Account.current.workload_management_enabled?
      filter_hash[:ticket].concat([
        { name: :planned_start_date, value: t('ticket.planned_start_date'), domtype: :date, operatortype: :date, effective_domtype: :date_time },
        { name: :planned_end_date, value: t('ticket.planned_end_date'), domtype: :date, operatortype: :date, effective_domtype: :date_time }
      ])
    end
    if Account.current.journeys_enabled?
      filter_hash[:ticket].concat([
        { name: :associated_journey, value: I18n.t('ticket.associated_journey'), domtype: :dropdown, choices: populate_journey_data,
         operatortype: :multi_select_choicelist}
      ])
    end
    filter_hash[:ticket] << fetch_config('ticket_filter_data', :portal) if ::Account.current.multiple_portals_itsm_enabled?
    filter_hash[:ticket].reject!(&:blank?)
    fetch_config('workspace_filters', filter_hash: filter_hash, options: { none: none, line_separator: LINE_SEPARATOR })
    filter_names = fetch_config('ticket_contact_filter_names')
    filter_names.each { |filter_name| add_contact_filters(filter_hash, filter_name) }
    # sandbox check can be removed once AMS is supported in sandbox
    add_alert_filters(filter_hash) if !Account.current.is_sandbox? && Ams.enabled_in_current_account? && module_type.eql?(:ticket)
  end

  def populate_journey_data
    JourneyService::Utils.journey_meta
  end

  # url_generator is used to fetch existing URL in workspace namespace. here we override the workspace id as global for msp
  # This is used to in seting the workspace id for tags in autocomplete endpoint
  # In ITSM it will return current workspace id
  # In MSP it will return global workspace id
  def route_workspace_id(options)
    return super unless Account.current.msp?
    Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  # Update ACTION_LABELS constant in lib/activities_log/transformers/modules/action_nodes_transformer.rb
  # if any values updated here
  def ticket_actions_def
    action_hash = [

      { name: :priority, value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:priority]), domtype: :dropdown,
        choices: ticket_priorities, unique_action: true }]
    if Account.current.urgency_impact_present?
      action_hash.concat([{ name: :impact, value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:impact]), domtype: :dropdown, choices: ticket_impacts, operatortype: :multi_select_choicelist, unique_action: true},
                          { name: :urgency, value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:urgency]), domtype: :dropdown, choices: ticket_urgencies, operatortype: :multi_select_choicelist, unique_action: true}])
    end
    action_hash.concat([{ name: :update_ticket_due_by, value: t('set_due_date'), domtype: :date, field_type: 'custom_date', choices: [], effective_domtype: :date_time }])
    action_hash.concat([
      fetch_config('ticket_action_for', :ticket_type, options: { ticket_types_for_action: ticket_types_for_action }),
      { name: :status, value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:status]), domtype: :dropdown,
        choices: ticket_statuses,
        unique_action: true },
      { name: :source, value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:source]), domtype: :dropdown, choices: ticket_sources },
      fetch_config('shared_entity_ticket_action_for', :department_id, options: { department_list: department_list }),
      add_category_action,
      { name: -1, value: LINE_SEPARATOR },
      add_set_description_action,
      { name: :add_note, value: t('add_note') , domtype: :note,
          choices: note_agents.unshift(lookup_choices([DATA_SOURCES_BY_TOKEN[:agents]])), place_holder: 'Select agents', type: 0 },
      { name: :add_tag, value: t('add_tags'), domtype: :text, choices: [none], field_type: :placeholder_text},
      set_cc_to_config,
      { name: :add_watcher, value: t('add_watchers'), domtype: :multiple_select,
        choices: add_watcher_choices, unique_action: true },
      { name: :add_task, value: t('dispatch.add_task'), domtype: :task, type: 0, fields: task_fields('ticket') }])
      action_hash.concat([fetch_config('shared_entity_ticket_action_for', :share_ticket_with, options: { add_sharer_choices: add_sharer_choices })])
      action_hash.concat([{ name: -1, value: LINE_SEPARATOR },
      trigger_webhook_action,
      populate_esm_action({ name: -1, value: LINE_SEPARATOR }),
      fetch_config('ticket_action_for', :workspace_id, options: { workspace_choices: workspace_choices, any: any }),
      { name: :responder_id, value: t('ticket.assign_to_agent'),
        domtype: :dropdown, choices: [[-2, t('admin.observer_rules.event_performer')], none].concat(responder_id_choices), unique_action: true },
      { name: :group_id, value: CustomTranslate.by_strategy('email_configs.info9'), domtype: :dropdown,
        choices: [none].concat(groups), unique_action: true }])
      if non_business_workspace?
        action_hash.push(fetch_config('ticket_action_for', :add_responder_group))
      end

      set_req_lookup_choices = lookup_choices([DATA_SOURCES_BY_TOKEN[:all_users]], true)

      action_hash.concat([
      { name: -1, value: LINE_SEPARATOR },
      fetch_config('ticket_action_for', :send_approval_mail, options: { approvers_choices: approvers_choices.unshift(lookup_choices), reply_emails: reply_emails, approval_choices: approval_choices }),
      fetch_config('shared_entity_ticket_action_for', :send_email_to, options: { send_email_to_choices: send_email_to_choices.unshift(lookup_choices), reply_emails: reply_emails }),

      *fetch_config(
        'set_requester_config',
        @workflow,
        set_req_lookup_choices,
        {
          action_name: msp_content_change('admin.workflow.set_requester'),
          department_head: msp_content_change('itil.departments.department_head'),
        }
      ),

      *fetch_config(
        'set_request_for_config',
        @workflow,
        set_req_lookup_choices,
        {
          action_name: I18n.t('admin.workflow.set_request_for'),
          department_head: msp_content_change('itil.departments.department_head'),
        }
      ),

      { name: :send_email_to_agent, value: t('send_email_to_agent'),
        domtype: :email_select, choices: [get_event_performer, assigned_agent].concat(workspace_agents), type: 0, from_email_choices: reply_emails},
      { name: :send_email_to_group, value: CustomTranslate.by_strategy('send_email_to_group'),
        domtype: :email_select, choices: [assigned_group].concat(groups) , type: 0, from_email_choices: reply_emails }, # Check for Assigned Groups
      { name: :send_email_to_requester, value: CustomTranslate.by_strategy('send_email_to_requester'), domtype: :email, type: 0, from_email_choices: reply_emails },
      { name: -1, value: LINE_SEPARATOR },
      { name: :delete_ticket, value: t('delete_the_ticket'), unique_action: true, :type => 0 },
      { name: :mark_as_spam, value: t('mark_as_spam'), unique_action: true, :type => 0 },
      { name: :skip_notification, value: t('dispatch.skip_notifications'), type:  0 },
      { name: :remove_tag, value: t('remove_tag'), domtype: :autocomplete_multiple_select, choices: [], data_url: url_generator('/search/autocomplete/tags'), unique_action: true }
    ])
    action_hash = action_hash.select{ |action| action.fetch(:condition, true) unless action.nil? }
    append_integration_actions(action_hash, true)
    if Account.current.workload_management_enabled?
      action_hash.insert(4, *[
        { name: :planned_start_date, value: t('set_planned_start_date_as'), domtype: :date, field_type: 'custom_date', choices: [], effective_domtype: :date_time },
        { name: :planned_end_date, value: t('set_planned_end_date_as'), domtype: :date, field_type: 'custom_date', choices: [], effective_domtype: :date_time },
        { name: :planned_effort, value: t('set_planned_effort_as'), domtype: :text, choices: [], field_type: 'custom_text' }
      ])
    end
    #to be removed when we cleanup append integration action in va rules
    action_hash.select{ |action| action.update({:type => 0}) if action[:domtype].eql?("slack".freeze)}
    add_doc_generation_actions(action_hash)
    action_hash.reject(&:blank?)
  end

  def task_fields(module_name, from_evaluator = false)
    task_form = Account.current.send("#{module_name}_task_form")
    fields = task_form.active_fields.select { |f| f.name != 'status' }
    default_fields = task_default_fields(from_evaluator)
    final_hash = build_task_fields_hash(fields, default_fields)
    return final_hash unless Workspace.multi_workspace_mode?
    add_workspace_info_to_fields(final_hash, module_name)
    final_hash
  end

  def build_task_fields_hash(fields, default_fields)
    fields.each_with_object([]) do |field, f_hash|
      next if field.name.in?(PlanningConcern::WLM_FIELDS + [FormService::ItTaskFields::DEFAULT_WORKSPACE_FIELD[:name]])
      f_hash.push(build_task_field_hash(field, default_fields))
    end
  end

  def build_task_field_hash(field, default_fields)
    {
      column_name: field.name,
      name: field.default ? default_fields[field.name.to_sym][:name] : field.name,
      label: field.name.eql?('title') ? default_fields[field.name.to_sym][:label] : field.translated_label,
      field_type: field.field_type,
      default: field.default,
      placeholder: field.placeholder,
      required: field.required_for_create,
      choices: build_task_field_choices(field, default_fields),
      date_only: field.date_only?
    }
  end

  def build_task_field_choices(field, default_fields)
    if field.default
      default_fields[field.name.to_sym][:choices]
    elsif field.field_type.eql?(:custom_dropdown)
      [[0, "..."]] + field.choices.map { |ch| [ch.id.to_i, ch.translated_value] }
    else
      nil
    end
  end

  def add_workspace_info_to_fields(final_hash, module_name)
    workspace_info = fetch_config('workspace_info')
    if workspace_info.present?
      workspace_info[:choices] = task_action_ws_choices(module_name)
      final_hash.insert(1, workspace_info)
    end
  end

  def task_action_ws_choices(module_name)
    if @workflow.present? && @workflow.module_id != Workflow::WF_MODULES_LIST['ittask']
      Account.current.workspaces.visible.collect do |ws|
        [ws.display_id, ws.name, "",
         ws.ws_option_data_attrs]
      end.prepend([0, I18n.t('admin.workflow.entity_workspace', placeholder: module_name.capitalize.to_s), "",
                   { 'data-logo-url' => AssetHelper.cdn_url('workspace/entity-workspace.svg'), 'data-logo-present' => true, 'data-logo-id' => '' }])
    else
      Account.current.workspaces.visible.collect do |ws|
        [ws.display_id, ws.name]
      end
    end
  end

  def task_default_fields(from_evaluator = false)
    if from_evaluator
      @default_fields ||= {
        group_id: { column_name: 'group_id', name: 'group_belongs', choices: [["", "..."]].concat(groups) },
        owner_id: { column_name: 'owner_id', name: 'owner_id', choices: [[0, "..."]].concat(agents) },
        notify_before: { column_name: 'notify_before', name: 'notify_before', choices: Itil::ItTask::NOTIFY_TIME_OPTIONS_FOR_SELECT },
        due_date: { name: 'due_in', choices: Helpdesk::SlaDetail::RESOLUTIONTIME_OPTIONS_FOR_SELECT },
        description: { name: 'note', choices: nil },
        title: { name: 'title', label: I18n.t('admin.workflow.forms.task.title'), choices: nil }
      }
    else
      @default_fields ||= { group_id: { name: 'group_belongs', choices: [["", "..."]].concat(groups) },
        owner_id: { name: 'assign_to', choices: [[0, "..."]].concat(agents) },
        due_date: { name: 'due_in', choices: Helpdesk::SlaDetail::RESOLUTIONTIME_OPTIONS_FOR_SELECT },
        notify_before: { name: 'notify_before', choices: Itil::ItTask::NOTIFY_TIME_OPTIONS_FOR_SELECT },
        description: { name: 'note', choices: nil },
        title: { name: 'title', label: I18n.t('admin.workflow.forms.task.title'), choices: nil } }
    end
  end

  def task_readers_def(reader_hash)
    choices = reader_common_filters.except!(*[:category, :department_id]).merge({
      title: I18n.t('admin.workflow.forms.task.title'),
      description: I18n.t('itil.task.note'),
      group_id: I18n.t('ticket.group'),
      status: I18n.t('itil.it_tasks.status'),
      due_date: I18n.t('itil.it_tasks.due_date'),
      notify_before: I18n.t('itil.it_tasks.notify'),
      planned_start_date: I18n.t('change_fields.fields.planned_start_date'),
      planned_end_date: I18n.t('change_fields.fields.planned_end_date'),
      planned_effort: I18n.t('problem_fields.fields.planned_effort'),
    })
    reader_hash[:task_fields] = {
      label: I18n.t('admin.placeholders.task_fields'),
      name: :task_fields,
      choices: choices,
      domtype:{
        TEXT: Va::Constants.bo_task_text,
        DROPDOWN: %w(status notify_before),
        NUMBER: Va::Constants.bo_task_number,
        AUTO_COMPLETE: Va::Constants.bo_task_auto_complete,
        RELATIONSHIP: Va::Constants.bo_task_auto_complete,
        DATE: Va::Constants.bo_task_date
      },
      source: task_source_field_meta
    }
    safe_send("#{task_parent_entity}_readers_def", reader_hash)
  end

  def asset_readers_def(reader_hash)
    choices = reader_common_filters.merge({
      name: I18n.t('cmdb.items.new.asset_name'),
      display_id: I18n.t('cmdb.items.new.display_id'),
      asset_tag: I18n.t('cmdb.items.new.asset_tag'),
      user_id: I18n.t('cmdb.items.new.used_by'),
      agent_id: I18n.t('cmdb.items.new.managed_by'),
      group_id: I18n.t('cmdb.items.new.group'),
      department_id: (current_account.msp_enabled? ? I18n.t('cmdb.items.new.department_msp') : I18n.t('cmdb.items.new.department')),
      location_id: I18n.t('cmdb.items.new.location'),
      impact: I18n.t('cmdb.items.new.impact'),
      asset_type_name: I18n.t('cmdb.items.new.ci_assets'),
      end_of_life: I18n.t('ci_type_fields.default_end_of_life'),
    })
    reader_hash[:asset_fields] = {
      label: I18n.t('admin.workflow.asset_properties'),
      name: :asset_fields,
      choices: choices,
      domtype:{
        TEXT: %w(name asset_tag),
        DROPDOWN: %w(status impact),
        AUTO_COMPLETE: %w(user_id agent_id group_id department_id location_id),
        RELATIONSHIP: %w(user_id agent_id group_id department_id location_id)
      }
    }
  end

  def ticket_readers_def(reader_hash)
    if fetch_config('can_populate_value?')
      reader_hash[:service_request_fields] = {
        label: I18n.t('admin.workflow.sr_fields'),
        name: :service_request_fields,
        choices:
        {
          requested_catalog_items: I18n.t('ticket.requested_items'),
          cost: I18n.t('ticket.service_cost'),
          delivery_time: I18n.t('catalog.category.item.estimated_delivery'),
          quantity: I18n.t('catalog.service_request.form.quantity'),
          requested_for: I18n.t('catalog.category.item.requested_for')
        },
        domtype:{
          DROPDOWN: %w(sr_custom_fields),
          NUMBER: %w(cost sr_custom_fields quantity delivery_time),
          TEXT: %w(sr_custom_fields),
          AUTO_COMPLETE: BO_SR_AUTOCOMPLETE,
          RELATIONSHIP: BO_SR_AUTOCOMPLETE,
          SECTION: %w(sr_custom_fields),
          DATE: %w(sr_custom_fields)
        },
        source: sr_source_field_meta
      }
      reader_hash[:service_request_fields][:choices][:sr_custom_fields] = I18n.t('admin.placeholders.custom_fields')
    end
    reader_hash[:ticket_fields] = add_ticket_readers
    reader_hash[:requester_fields] = add_user_readers('requester')
    reader_hash[:requested_for_fields] = add_user_readers('requested_for')
  end

  def add_ticket_readers
    choices = reader_common_filters.except!(:owner_id).merge({
      responder_id: I18n.t('ticket.agent'),
      from_email: I18n.t('from_email'),
      to_emails: I18n.t('to_email'),
      ticket_type: I18n.t('ticket.type'),
      source: ticket_fields_custom_label[:source],
      status: ticket_fields_custom_label[:status],
      priority: ticket_fields_custom_label[:priority],
      wf_department_head: msp_content_change('itil.departments.department_head'),
      wf_reporting_manager: I18n.t('user.reporting_manager'),
      last_interaction: I18n.t('last_interaction'),
      inbound_count: I18n.t('ticket.inbound_count'),
      outbound_count: I18n.t('ticket.outbound_count'),
      due_by: I18n.t('ticket.due_by')
    })
    choices = choices.merge!({ impact: ticket_fields_custom_label[:impact], urgency: ticket_fields_custom_label[:urgency]}) if Account.current.urgency_impact_present?
    ticket_filters = {
      label: I18n.t('admin.workflow.placeholders.ticket_fields'),
      name: :ticket_fields,
      choices: choices,
      domtype:{
        TEXT: Va::Constants.bo_tckt_text,
        DROPDOWN: Account.current.urgency_impact_present? ? Va::Constants.bo_tckt_impact_urgency : Va::Constants.bo_tkt_dd,
        NUMBER: Va::Constants.bo_tckt_number,
        AUTO_COMPLETE: Va::Constants.bo_tckt_auto_complete,
        RELATIONSHIP: Va::Constants.bo_tckt_auto_complete,
        SECTION: Va::Constants.bo_section,
        DATE: %w(due_by)
      },
      source: tcpr_source_field_meta(:ticket)
    }
    ticket_filters
  end

  # Update EVENT_LABELS constant in lib/activities_log/transformers/modules/event_nodes_transformer.rb
  # if any values updated here
  def problem_events_def 
  events = [[:itil_action, :problem, :dropdown, [ [:create, t("observer_events.reported")]], 1],
        [:priority, :priority, :dropdown, [any].concat(Itil::ProblemConstants.priorities_list_name), 2],
        [:status, :status, :dropdown, [any_status].concat(itil_module_statuses), 2],
        [:impact, :impact_is_changed, :dropdown, [ any ].concat(Itil::ProblemConstants.impact_list_name), 2],
        workflow_workspace_data[:event],
        non_global_wf_data[:event],
        [ -1, :line_separator, nil, nil, nil],
        add_category_event,
        populate_node_choice([:group_id, :group, :dropdown, [any_group, none].concat(groups), 2]),
        [:owner_id, :agent, :dropdown, [any, none].concat(workspace_agents), 2],
        [ -1, :line_separator, nil, nil, nil],
        [:note, :note, :label, nil, 0],
        [:problem_workaround, :work_around_is_added, :label, nil, 0],
        [:problem_solution, :solution_is_added, :label, nil, 0]
      ]
      events.concat(associated_ci_events_def) if Account.current.ham_enabled?
      events.reject(&:blank?)
  end

  def problem_system_events_def
    [
      {
        name: :sla_violated,
        domtype: :label,
        choices: nil,
        type: 0
      }
    ]
  end

  # Update get_problem_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def problem_filters_def filter_hash
      filter_hash[:problem] = [
        { :name => :subject, :value => t('ticket.subject'), :domtype => :text,
          :operatortype => :text },
        { :name => :description, :value => t('description'), :domtype => :paragraph,
          :operatortype => :text }, 
        workflow_workspace_data[:condition],
        { :name => :subject_or_description, :value =>  t('subject_or_description'),
          :domtype => :text, :operatortype => :text },
        { name: :all_attachments, value: t('admin.workflow.attachments'), domtype: :text, operatortype: :association_list_array },
        { :name => :priority, :value => t('ticket.priority'), :domtype => :dropdown, 
          :choices => Itil::ProblemConstants.priorities_list_name, :operatortype => :multi_select_choicelist },
        { :name => :status, :value => t('ticket.status'), :domtype => :dropdown,
         :choices => itil_module_statuses, :operatortype => :multi_select_choicelist},
         add_category_filter,
        { :name => :impact, :value => t('admin.observer_rule.impact'), :domtype => :dropdown, 
          :choices => Itil::ProblemConstants.impact_list_name,:operatortype => :multi_select_choicelist },
        { :name => :owner_id, :value => I18n.t('ticket.agent'), :domtype => :dropdown,
          operatortype: :multi_select_choicelist, choices: [none].concat(workspace_agents) },
        populate_node_choice({name: :group_id, value: I18n.t('ticket.group'), domtype: :dropdown,
          operatortype: :multi_select_object_id, choices: [none].concat(groups) }),
        { name: :department_id, value: msp_content_change('department_name'),
          operatortype: :multi_select_object_id }.merge(dep_hash)
      ].reject(&:blank?)
      filter_hash[:problem].concat([{ name: :due_by, value: t('problem_fields.fields.due_by'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time }])
      filter_hash[:problem].concat([
        { name: :planned_start_date, value: t('problem_fields.fields.planned_start_date'), domtype: :date, operatortype: :date, effective_domtype: :date_time },
        { name: :planned_end_date, value: t('problem_fields.fields.planned_end_date'), domtype: :date, operatortype: :date, effective_domtype: :date_time }
      ]) if Account.current.workload_management_enabled?
      filter_hash[:problem].concat(common_filters)
      filter_hash[:problem].reject!(&:blank?)
      filter_hash[:problem]
  end

  # Update ACTION_LABELS constant in lib/activities_log/transformers/modules/action_nodes_transformer.rb
  # if any values updated here
  def problem_actions_def 
      action_hash = [
        { :name => :priority, :value => t('set_priority_as'), :domtype => :dropdown, 
          :choices => Itil::ProblemConstants.priorities_list_name, :unique_action => true },
        { :name => :status, :value => t('set_status_as'), :domtype => :dropdown, 
          :choices =>itil_module_statuses,:unique_action => true }, 
        add_category_action,
        { :name => :impact, :value => t('admin.observer_rule.set_impact_as'), :domtype => :dropdown, 
          :choices => Itil::ProblemConstants.impact_list_name, :unique_action => true } ,
        { :name => :department_id, :value => msp_content_change('dispatch.set_department'),
          :unique_action => true }.merge(action_dep_hash),  
        { :name => -1, :value => LINE_SEPARATOR },
        workflow_workspace_data[:action],
        { name: :group_id, value: t('email_configs.info9'), domtype: :dropdown,
          choices: groups, unique_action: true },
        { :name => :owner_id, :value => t('ticket.assign_to_agent'), :domtype => :dropdown,
          choices: workspace_agents, unique_action: true },
        { :name => -1, :value => LINE_SEPARATOR },
        add_set_description_action,
        { :name => :add_note, :value => t('add_note') , :domtype => :note,
          :choices => note_agents, :place_holder => "Select agents", :type => 0},
        { name: :add_task, value: t('dispatch.add_task'), domtype: :task, type: 0, fields: task_fields('problem') },
        trigger_webhook_action,
        { :name => -1, :value => LINE_SEPARATOR },
        { name: :send_email_to_group, value: t('send_email_to_group'),
          domtype: :email_select, choices: [assigned_group].concat(groups), type: 0 },
        { :name => :send_email_to_agent, :value => t('send_email_to_agent'),
          :domtype => :email_select,
          choices: [assigned_agent, get_event_performer].concat(workspace_agents), type: 0 },
        { :name => :itil_email_to_requester, :value => t('send_email_to_requester'),
          :domtype => :email, :type => 0 }
      ].reject(&:blank?)
      action_hash.insert(4, { name: :due_by, value: t('set_due_date'), domtype: :date, field_type: 'custom_date', choices: [], effective_domtype: :date_time })
      if Account.current.workload_management_enabled?
        action_hash.insert(5, *[
          { name: :planned_start_date, value: t('set_planned_start_date_as'), domtype: :date, field_type: 'custom_date', choices: [], effective_domtype: :date_time },
          { name: :planned_end_date, value: t('set_planned_end_date_as'), domtype: :date, field_type: 'custom_date', choices: [], effective_domtype: :date_time },
          { name: :planned_effort, value: t('set_planned_effort_as'), domtype: :text, choices: [], field_type: 'custom_text' }
        ])
      end
      action_hash.concat([{ name: :add_itil_watcher, value: t('add_watchers'), domtype: :multiple_select,
        choices: agents, unique_action: true }])
      action_hash
  end

  def problem_readers_def(reader_hash)
    choices = reader_common_filters.merge({
      impact: I18n.t('admin.observer_rule.impact'),
      due_by: I18n.t('problem_fields.fields.due_by')
    })
    reader_hash[:problem_fields] = {
      label: I18n.t('admin.workflow.placeholders.problem_fields'),
      name: :problem_fields,
      choices: choices,
      domtype:{
        TEXT: Va::Constants.bo_itil_text,
        DROPDOWN: Va::Constants.bo_problem_dd,
        NUMBER: Va::Constants.bo_problem_number,
        AUTO_COMPLETE: Va::Constants.bo_itil_auto_complete,
        RELATIONSHIP: Va::Constants.bo_itil_auto_complete,
        SECTION: Va::Constants.bo_section,
        DATE: %w(due_by)
      },
      source: tcpr_source_field_meta(:problem)
    }
  end

  # Update EVENT_LABELS constant method in lib/activities_log/transformers/modules/event_nodes_transformer.rb
  # if any values updated here
  def change_events_def
      events = [
        [:itil_action, :change, :dropdown, [ [:create, t("observer_events.created")], [:update, t('observer_events.updated')]], 1],
        [:priority, field_label(:priority), :dropdown, [any].concat(Itil::ChangeConstants.priorities_list_name), 2],
        [:status, field_label(:status), :dropdown, [any_status].concat(itil_module_statuses), 2],
        [:impact, field_label(:impact), :dropdown, [ any ].concat(Itil::ChangeConstants.impact_list_name), 2],
        [:risk, field_label(:risk), :dropdown, [ any ].concat(Itil::ChangeConstants.risk_list_name), 2],
        [:change_type, field_label(:change_type), :dropdown, [ ['--', t('admin.observer_rule.any_change_type')] ].concat(Itil::ChangeTypeUtils.change_type_list_name), 2],
        [:approval_status, :approval_status_changed, :dropdown, [any].concat(approval_options), 2],
        [:planned_start_date, :planned_start_date, :label, nil, 0],
        [:planned_end_date, :planned_end_date, :label, nil, 0],
        workflow_workspace_data[:event],
        non_global_wf_data[:event],
        [ -1, :line_separator, nil, nil, nil],
        add_category_event,
        populate_node_choice([:group_id, :group, :dropdown, [any_group, none].concat(groups), 2]),
        [:owner_id, :agent, :dropdown, [any, none].concat(workspace_agents), 2],
        [ -1, :line_separator, nil, nil, nil]
      ]
      events.concat(associated_ci_events_def) if Account.current.ham_enabled?
      events << impacted_service_event_def
      note_event = Account.current.portal_config?(:request_for_change) ? [:note_type, :note_type, :label, [any, [:public, t('itil.shared.note_form.public_note')], [:private, t('itil.shared.note_form.private_note')] ], 1] : [:note, :note, :label, nil, 0]
      events.concat([note_event]).reject(&:blank?)
  end

  def change_system_events_def
    [
      {
        name: :sla_violated,
        domtype: :label,
        choices: nil,
        type: 0
      }
    ]
  end

  # Update get_change_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def change_filters_def filter_hash
     filter_hash[:change] = 
      [
        { :name => :subject, :value => t('ticket.subject'), :domtype => :text,
          :operatortype => :text },
        { :name => :description, :value => t('description'), :domtype => :paragraph,
          :operatortype => :text},
        workflow_workspace_data[:condition],
        { :name => :subject_or_description, :value =>  t('subject_or_description'),
          :domtype => :text, :operatortype => :text },
        { name: :all_attachments, value: t('admin.workflow.attachments'), domtype: :text, operatortype: :association_list_array },
        { name: :priority, value: field_label(:priority), domtype: :dropdown,
          choices: Itil::ChangeConstants.priorities_list_name, operatortype: :multi_select_choicelist },
        { name: :status, value: field_label(:status), domtype: :dropdown,
         :choices => itil_module_statuses, :operatortype => :multi_select_choicelist},
         add_category_filter,
        { name: :impact, value: field_label(:impact), domtype: :dropdown,
          choices: Itil::ChangeConstants.impact_list_name, operatortype: :multi_select_choicelist},
        { name: :change_type, value: field_label(:change_type), domtype: :dropdown,
          choices: Itil::ChangeTypeUtils.change_type_list_name, operatortype: :multi_select_choicelist},
        { name: :risk, value: field_label(:risk), domtype: :dropdown,
          choices: Itil::ChangeConstants.risk_list_name, operatortype: :multi_select_choicelist },
        { :name => :approval_status, :value => t('admin.observer_rule.approval_status_condition'), :domtype => :dropdown, 
          :choices => Itil::ChangeConstants.approval_status_list_name,:operatortype => :multi_select_choicelist},  
        { :name => :owner_id, :value => I18n.t('ticket.agent'), :domtype => :dropdown,
          operatortype: :multi_select_choicelist, choices: [none].concat(workspace_agents) },
        populate_node_choice({ name: :group_id, value: I18n.t('ticket.group'), domtype: :dropdown,
          operatortype: :multi_select_object_id, choices: [none].concat(groups) }),
        { name: :department_id, value: msp_content_change('department_name'), operatortype: :multi_select_object_id }.merge(dep_hash)
      ]
     filter_hash[:change].concat([{ name: :planned_start_date, value: t('change_fields.fields.planned_start_date'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time },
      { name: :planned_end_date, value: t('change_fields.fields.planned_end_date'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time }])
     filter_hash[:change].push *mw_bw_condition
     filter_hash[:change].concat(common_filters)
     filter_hash[:change].concat(impacted_service_filter)
     filter_hash[:change].reject!(&:blank?)
     add_contact_filters(filter_hash, 'requester')
     add_devops_item_filters(filter_hash) if Account.current.devops_platform_enabled? && !@workflow_type.eql?(Workflow::Constants::SCHEDULED_WF_TYPE)
  end

  # Update ACTION_LABELS constant in lib/activities_log/transformers/modules/action_nodes_transformer.rb
  # if any values updated here
  def change_actions_def
    action_hash = [
      { name: :priority, value: I18n.t('set_field_label_as', custom_field_name: field_label(:priority)), domtype: :dropdown,
        choices: Itil::ChangeConstants.priorities_list_name, unique_action: true},
      { name: :status, value: I18n.t('set_field_label_as', custom_field_name: field_label(:status)), domtype: :dropdown,
        :choices =>itil_module_statuses, :unique_action => true },
      add_category_action, 
      { name: :impact, value: I18n.t('set_field_label_as', custom_field_name: field_label(:impact)), domtype: :dropdown,
        choices: Itil::ChangeConstants.impact_list_name, unique_action: true },
      { name: :risk, value: I18n.t('set_field_label_as', custom_field_name: field_label(:risk)), domtype: :dropdown,
        choices: Itil::ChangeConstants.risk_list_name, unique_action: true },
      { name: :planned_start_date, value: t('set_planned_start_date_as'), domtype: :date,
        field_type: 'custom_date', choices: [], effective_domtype: :date_time },
      { name: :planned_end_date, value: t('set_planned_end_date_as'), domtype: :date,
        field_type: 'custom_date', choices: [], effective_domtype: :date_time },
      { name: :change_type, value: I18n.t('set_field_label_as', custom_field_name: field_label(:change_type)), domtype: :dropdown,
        :choices =>Itil::ChangeTypeUtils.change_type_list_name, :unique_action => true },
      { :name => :department_id, :value => msp_content_change('dispatch.set_department'),
        :unique_action => true }.merge(action_dep_hash),  
      { :name => -1, :value => LINE_SEPARATOR },
      workflow_workspace_data[:action],
      { name: :group_id, value: t('email_configs.info9'), domtype: :dropdown,
          choices: groups, unique_action: true },

      *fetch_config(
        'set_requester_config',
        @workflow,
        lookup_choices([DATA_SOURCES_BY_TOKEN[:all_users]], true),
        {
          action_name: msp_content_change('admin.workflow.set_requester'),
          department_head: msp_content_change('itil.departments.department_head'),
        }
      ),

      { name: :owner_id, value: t('ticket.assign_to_agent'), domtype: :dropdown,
        choices: [none].concat(responder_id_choices), unique_action: true }, # Check for event performing agent
      { :name => -1, :value => LINE_SEPARATOR },
      send_approval_mail_change,
      { :name => :send_email_to, :value => t('dispatch.send_email_to'), :domtype => :email_select,
        choices: send_email_to_choices_changes.unshift(lookup_choices)},
      { name: :send_email_to_group, value: t('send_email_to_group'),
          domtype: :email_select, choices: [assigned_group].concat(groups), type: 0 },
      { :name => :send_email_to_agent, :value => t('send_email_to_agent'),
        :domtype => :email_select,
        choices: [assigned_agent, get_event_performer].concat(workspace_agents), type: 0},
      { :name => :itil_email_to_requester, :value => t('send_email_to_requester'),
        :domtype => :email, :type => 0 },
      { name: -1, value: LINE_SEPARATOR },
      add_set_description_action,
      { :name => :add_note, :value => t('add_note') , :domtype => :note,
        choices: note_agents.unshift(lookup_choices([DATA_SOURCES_BY_TOKEN[:agents]])),  place_holder: "Select agents", type: 0},
      { name: :add_task, value: t('dispatch.add_task'), domtype: :task, type: 0, fields: task_fields('change') },
      trigger_webhook_action
    ].reject(&:blank?)
    action_hash.insert(7, { name: :planned_effort, value: t('set_planned_effort_as'), domtype: :text, choices: [], field_type: 'custom_text' }) if Account.current.workload_management_enabled?
    action_hash.concat([{ name: :add_itil_watcher, value: t('add_watchers'), domtype: :multiple_select, choices: agents, unique_action: true }])
    action_hash.insert(8, { name: :approval_status, value: I18n.t('admin.workflow.set_change_approval_status_as'), domtype: :dropdown, choices: Itil::ChangeConstants.approval_status_list_name_for, unique_action: true}) if Account.current.devops_platform_enabled?
    action_hash
  end

  def change_readers_def(reader_hash)
    choices = reader_common_filters.merge({
                  impact: I18n.t('admin.observer_rule.impact'),
                  change_type: field_label(:change_type),
                  risk: I18n.t('admin.observer_rule.risk'),
                  approval_status: I18n.t('admin.observer_rule.approval_status_condition'),
                  planned_start_date: I18n.t('change_fields.fields.planned_start_date'),
                  planned_end_date: I18n.t('change_fields.fields.planned_end_date')
              })
    if Account.current.itam_powered_from_device42?
      choices[:impacted_d42_business_service_ids] = I18n.t('admin.workflow.placeholders.impacted_business_services')
    else
      choices[:impacted_service_ids] = I18n.t('itil.change.associated_impacted_services')
    end
    choices[:status] = field_label(:status)
    reader_hash[:change_fields] = {
      label: I18n.t('admin.workflow.placeholders.change_fields'),
      name: :change_fields,
      choices: choices,
      domtype:{
        TEXT: Va::Constants.bo_itil_text,
        DROPDOWN: Va::Constants.bo_change_dd,
        NUMBER: Va::Constants.bo_change_number,
        AUTO_COMPLETE: (Va::Constants.bo_itil_auto_complete | Va::Constants.impacted_service_id),
        RELATIONSHIP: (Va::Constants.bo_itil_auto_complete | Va::Constants.impacted_service_id),
        SECTION: Va::Constants.bo_section,
        DATE: %w(planned_start_date planned_end_date)
      },
      source: tcpr_source_field_meta(:change)
    }
  end

  # Update EVENT_LABELS constant in lib/activities_log/transformers/modules/event_nodes_transformer.rb
  # if any values updated here
  def release_events_def
    events = [[:itil_action, :release, :dropdown, [ [:create, t("observer_events.created")]], 1],
        [:priority, :priority, :dropdown, [any].concat(Itil::ReleaseConstants.priorities_list_name), 2],
        [:status, :status, :dropdown, [any_status].concat(itil_module_statuses), 2],
        [:release_type, :release_type_is_changed, :dropdown, [ any ].concat(Itil::ReleaseConstants.release_type_list_name), 2],
        workflow_workspace_data[:event],
        non_global_wf_data[:event],
        [ -1, :line_separator, nil, nil, nil],
        add_category_event,
        populate_node_choice([:group_id, :group, :dropdown, [any_group, none].concat(groups), 2]),
        [:owner_id, :agent, :dropdown, [any, none].concat(workspace_agents), 2],
        [ -1, :line_separator, nil, nil, nil],
        [:note, :note, :label, nil, 0]]
    events.concat(associated_ci_events_def) if Account.current.ham_enabled?
    events.reject(&:blank?)
  end

  def release_system_events_def
    []
  end

  # Update get_release_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def release_filters_def filter_hash
      filter_hash[:release] = 
      [
        { :name => :subject, :value => t('ticket.subject'), :domtype => :text,
          :operatortype => :text },
        { :name => :description, :value => t('description'), :domtype => :paragraph,
          :operatortype => :text},
        workflow_workspace_data[:condition],
        { :name => :subject_or_description, :value =>  t('subject_or_description'),
          :domtype => :text, :operatortype => :text },
        { name: :all_attachments, value: t('admin.workflow.attachments'), domtype: :text, operatortype: :association_list_array },
        { :name => :release_type, :value => t('admin.observer_rule.release_type'), :domtype => :dropdown,
         :choices =>Itil::ReleaseConstants.release_type_list_name, :operatortype => :multi_select_choicelist},
        { :name => :priority, :value => t('ticket.priority'), :domtype => :dropdown, 
          :choices => Itil::ReleaseConstants.priorities_list_name, :operatortype => :multi_select_choicelist },
        { :name => :status, :value => t('ticket.status'), :domtype => :dropdown,
         :choices =>itil_module_statuses, :operatortype => :multi_select_choicelist},
         add_category_filter,
        { :name => :owner_id, :value => I18n.t('ticket.agent'), :domtype => :dropdown,
        operatortype: :multi_select_choicelist, choices: [none].concat(workspace_agents) },
        populate_node_choice({ name: :group_id, value: I18n.t('ticket.group'), domtype: :dropdown,
          operatortype: :multi_select_object_id, choices: [none].concat(groups) }),
        { name: :department_id, value: msp_content_change('department_name'), operatortype: :multi_select_object_id }.merge(dep_hash)
      ].reject(&:blank?)
      filter_hash[:release].concat([{ name: :planned_start_date, value: t('release_fields.fields.planned_start_date'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time },
      { name: :planned_end_date, value: t('release_fields.fields.planned_end_date'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time },
      { name: :work_start_date, value: t('release_fields.fields.work_start_date'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time },
      { name: :work_end_date, value: t('release_fields.fields.work_end_date'), domtype: :date_time, operatortype: :date, effective_domtype: :date_time }])
      filter_hash[:release].concat(common_filters)
      filter_hash[:release].reject!(&:blank?)
      filter_hash[:release]
  end

  # Update ACTION_LABELS constant in lib/activities_log/transformers/modules/action_nodes_transformer.rb
  # if any values updated here
  def release_actions_def
      action_hash = [
        { :name => :priority, :value => t('set_priority_as'), :domtype => :dropdown, 
          :choices => Itil::ReleaseConstants.priorities_list_name, :unique_action => true},
        { :name => :status, :value => t('set_status_as'), :domtype => :dropdown, 
          :choices =>itil_module_statuses, :unique_action => true },
        add_category_action,
        { name: :planned_start_date, value: t('set_planned_start_date_as'), domtype: :date,
          field_type: 'custom_date', choices: [], effective_domtype: :date_time },
        { name: :planned_end_date, value: t('set_planned_end_date_as'), domtype: :date,
          field_type: 'custom_date', choices: [], effective_domtype: :date_time },
        { :name => :release_type, :value => t('admin.observer_rule.set_release_type_as'), :domtype => :dropdown, 
          :choices => Itil::ReleaseConstants.release_type_list_name,:unique_action => true},
        { :name => :department_id, :value => msp_content_change('dispatch.set_department'),
          :unique_action => true }.merge(action_dep_hash),
        { name: -1, value: LINE_SEPARATOR }, 
        workflow_workspace_data[:action],
       { name: :group_id, value: t('email_configs.info9'), domtype: :dropdown,
          choices: [none].concat(groups), unique_action: true },
        { :name => :owner_id, :value => t('ticket.assign_to_agent'), :domtype => :dropdown,
          choices: [none].concat(workspace_agents), unique_action: true },
        { name: -1, value: LINE_SEPARATOR },
        add_set_description_action,
        { :name => :add_note, :value => t('add_note') , :domtype => :note,
          :choices => note_agents, :place_holder => "Select agents", :type => 0},
        { name: :add_task, value: t('dispatch.add_task'), domtype: :task, type: 0, fields: task_fields('release') },
       trigger_webhook_action,
        { name: -1, value: LINE_SEPARATOR },
        { name: :send_email_to_group, value: t('send_email_to_group'),
          domtype: :email_select, choices: [assigned_group].concat(groups), type: 0 },
        { :name => :send_email_to_agent, :value => t('send_email_to_agent'),
          :domtype => :email_select,
          choices: [assigned_agent, get_event_performer].concat(workspace_agents), type: 0},
        { :name => :itil_email_to_requester, :value => t('send_email_to_requester'),
          :domtype => :email, :type => 0 }  
      ].reject(&:blank?)
      action_hash.insert(5, { name: :planned_effort, value: t('set_planned_effort_as'), domtype: :text, choices: [], field_type: 'custom_text' }) if Account.current.workload_management_enabled?
      action_hash.concat([{ name: :add_itil_watcher, value: t('add_watchers'), domtype: :multiple_select, choices: agents, unique_action: true }])
      action_hash
  end

  def release_readers_def(reader_hash)
    choices = reader_common_filters.merge({
      release_type: I18n.t('admin.observer_rule.release_type'),
      planned_start_date: I18n.t('release_fields.fields.planned_start_date'),
      planned_end_date: I18n.t('release_fields.fields.planned_end_date'),
      work_start_date: I18n.t('release_fields.fields.work_start_date'),
      work_end_date: I18n.t('release_fields.fields.work_end_date')
    })
    reader_hash[:release_fields] = {
      label: I18n.t('admin.workflow.placeholders.release_fields'),
      name: :release_fields,
      choices: choices,
      domtype:{
        TEXT: Va::Constants.bo_itil_text,
        DROPDOWN: Va::Constants.bo_release_dd,
        NUMBER: Va::Constants.bo_release_number,
        AUTO_COMPLETE: Va::Constants.bo_itil_auto_complete,
        RELATIONSHIP: Va::Constants.bo_itil_auto_complete,
        SECTION: Va::Constants.bo_section,
        DATE: %w(planned_start_date planned_end_date work_start_date work_end_date)
      },
      source: tcpr_source_field_meta(:release)
    }
  end

  def application_user_events_def
    workspace_agents # just calling this to set the @workspace_agents, this will be removed when this is implemented correctly.
    [] # to be coded.
  end

  def application_user_actions_def
    action_hash = [
      {name:  :send_email_to, value: t('dispatch.send_email_to'), domtype: :email_select,
       choices: [[Va::Action::SOFTWARE_USER, t("admin.workflow.application_user")]], from_email_choices: reply_emails }
    ].reject(&:blank?)
    action_hash
  end

  def application_user_filters_def(filter_hash)
    add_application_filters(filter_hash)
    filter_hash[:application_user] = [
      { name: :user_name, value: I18n.t("user_name"), domtype: :text, operatortype: :text },
      { name: :user_email, value: I18n.t("user_email"), domtype: :autocomplete, data_url: all_users_search_autocomplete_index_path, operatortype: :email },
      { name: :usage_percentage, value: I18n.t('cmdb.application_user.usage_percentage'),  domtype: :number, operatortype: :numeric },
      { name: :user_department_id, value: msp_content_change('department_name'), operatortype: :multi_dropdown }.merge(dep_hash),
      { name: :user_staleness_value, value: I18n.t('cmdb.application_user.state'), domtype: :dropdown, choices: Software::ApplicationUserConstants.staleness_state_list, operatortype: :multi_select_choicelist },
      { name: :source_id, value: I18n.t('cmdb.application_user.source'), domtype: :dropdown, choices: Software::ApplicationUserConstants.source_list, operatortype: :multi_select_choicelist },
      { name: :first_used, value: I18n.t('cmdb.application_user.first_used'), domtype: :date, operatortype: :date, effective_domtype: :date_time },
      { name: :last_used, value: I18n.t('cmdb.application_user.last_used'), domtype: :date, operatortype: :date, effective_domtype: :date_time },
      { name: :allocated_date, value: I18n.t('cmdb.application_user.allocated_date'), domtype: :date, operatortype: :date, effective_domtype: :date_time },
      { name: :contract, value: I18n.t('cmdb.application_user.license'), domtype: :autocomplete_multiple_select, data_url: contracts_search_autocomplete_index_path, operatortype: :multi_dropdown, choices: [] }
    ].reject(&:blank?)
    add_contact_filters(filter_hash, 'user')
    filter_hash['user'].each do |filter|
      filter[:getter] = 'user_field'
    end
    filter_hash
  end

  def add_application_filters(filter_hash)
    filter_hash[:application] = [
      { name: :software_name, value: I18n.t('export_data.fields.sam.application.name'), getter: 'application_field', domtype: :autocomplete_multiple_select_subconditions, data_url: applications_search_autocomplete_index_path, operatortype: :positive_list_array, choices: [] },
      { name: :status, value:  I18n.t("export_data.fields.sam.application.status"), getter: 'application_field', domtype: :dropdown, choices: Software::ApplicationConstants.status_list, operatortype: :multi_select_choicelist },
      { name: :category, value: I18n.t("export_data.fields.sam.application.category"), getter: 'application_field', domtype: :dropdown, choices: Software::ApplicationConstants.category_list, operatortype: :multi_select_choicelist },
      { name: :type, value: I18n.t('export_data.fields.sam.application.type'), getter: 'application_field', domtype: :dropdown, choices: Software::ApplicationConstants.type_list, operatortype: :multi_select_choicelist },
      { name: :users_count, value: I18n.t('export_data.fields.sam.application.user_count'), getter: 'application_field',  domtype: :number, operatortype: :numeric },
      { name: :installations_count, value: I18n.t('export_data.fields.sam.application.installation_count'), getter: 'application_field',  domtype: :number, operatortype: :numeric },
      { name: :contract_value, value: I18n.t('export_data.fields.sam.application.contract_value'), getter: 'application_field',  domtype: :number, field_type: :cost, operatortype: :numeric },
      { name: :source_id, value: I18n.t('export_data.fields.sam.application.sources'), getter: 'application_field', domtype: :dropdown, choices: Software::ApplicationConstants.source_list, operatortype: :multi_select_choicelist },
      { name: :managed_by, value: I18n.t('export_data.fields.sam.application.managed_by_email'), getter: 'application_field', domtype: :dropdown, choices: agents, operatortype: :multi_select_choicelist },
      { name: :publisher, value: I18n.t("export_data.fields.sam.application.publisher"), getter: 'application_field', domtype: :dropdown, choices: Software::ApplicationConstants.publisher_list, operatortype: :multi_select_choicelist },
      workflow_workspace_data[:condition],
    ].reject(&:blank?)
    filter_hash
  end

  def application_user_readers_def(reader_hash)
    reader_hash[:application_user_fields] = {}
    choices = reader_common_filters.merge({
      name: I18n.t('cmdb.application_user.name'),
      staleness_state: I18n.t('cmdb.application_user.state'),
      application_id: I18n.t('cmdb.application_user.associated_software'),
      user_id: I18n.t('cmdb.application_user.user'),
      contract_id: I18n.t('cmdb.application_user.license'),
      department_id: I18n.t('cmdb.application_user.department'),
      allocated_date: I18n.t('cmdb.application_user.allocated_date'),
      first_used: I18n.t('cmdb.application_user.first_used'),
      last_used: I18n.t('cmdb.application_user.last_used'),
      usage_percentage: I18n.t('cmdb.application_user.usage_percentage')
    })
    reader_hash[:application_user_fields] = {
      label: I18n.t('admin.workflow.placeholders.application_user_fields'),
      name: :application_user_fields,
      choices: choices,
      domtype:{
        TEXT: %w(name),
        NUMBER: %w(usage_percentage),
        DROPDOWN: %w(staleness_state),
        AUTO_COMPLETE: %w(user_id application_id department_id contract_id),
        RELATIONSHIP: %w(user_id application_id department_id contract_id),
        DATE: %w(allocated_date first_used last_used)
      }
    }
  end

  def itil_module_actions(associated_module)
    [
      (associated_module.to_sym == :ticket) ? { name: :status, value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:status]), domtype: :dropdown,
        choices: Helpdesk::TicketStatus.status_names(current_account), unique_action: true} : { name: :status, value: t('set_status_as'), domtype: :dropdown,
        choices: Itil::Status.statuses_list(current_account, associated_module).collect { |x| x.reverse }, unique_action: true },
      { :name => -1, :value => LINE_SEPARATOR },
      add_set_description_action,
      { :name => :add_note, :value => t('add_note') , :domtype => :note,
        :choices => note_agents, :place_holder => "Select agents"},  
      { :name => -1, :value => LINE_SEPARATOR },
      populate_node_choice({ name: :send_email_to_group, value: t('send_email_to_group'),
          domtype: :email_select, choices: [assigned_group].concat(groups) }),
      { :name => :send_email_to_agent, :value => t('send_email_to_agent'),
        :domtype => :email_select,:choices => [assigned_agent].concat(agents) }
    ].reject(&:blank?)
  end

  def reader_common_filters
    filters_hash = {
      subject: I18n.t('ticket.subject'),
      description: I18n.t('description'),
      priority: I18n.t('ticket.priority'),
      status: I18n.t('ticket.status'),
      owner_id: I18n.t('ticket.agent'),
      group_id: I18n.t('ticket.group'),
      department_id: msp_content_change('department_name')
    }
    filters_hash.merge!({ category: I18n.t('catalog.item.category') }) if Account.current.features_included?(:default_category)
    if Account.current.itam_powered_from_device42?
      filters_hash.merge!(associated_d42_asset_ids: I18n.t('admin.workflow.placeholders.associated_inventory_assets'), associated_d42_device_ids: I18n.t('admin.workflow.placeholders.associated_inventory_devices'), associated_d42_resource_ids: I18n.t('admin.workflow.placeholders.associated_inventory_resources'), associated_d42_business_service_ids: I18n.t('admin.workflow.placeholders.associated_business_services'))
    else
      filters_hash[:associated_asset_ids] = I18n.t('ticket.associated_assets')
    end
    filters_hash
  end

  def tickets_actions
    [
      { name: :status, value: t('set_field_label_as', custom_field_name: ticket_fields_custom_label[:status]), domtype: :dropdown,
        choices: Helpdesk::TicketStatus.status_names(current_account), unique_action: true },
      { :name => -1, :value => LINE_SEPARATOR },
      add_set_description_action,
      { :name => :add_note, :value => t('add_note') , :domtype => :note,
        :choices => note_agents, :place_holder => "Select agents"},  
      { :name => -1, :value => LINE_SEPARATOR },
      populate_node_choice({ name: :send_email_to_group, value: t('send_email_to_group'),
          domtype: :email_select, choices: [assigned_group].concat(groups) }),
      { :name => :send_email_to_agent, :value => t('send_email_to_agent'),
        domtype: :email_select, choices: [assigned_agent].concat(workspace_agents) },
      { name: :send_email_to_requester, value: t('send_email_to_requester'), domtype: :email, type: 0 }
    ]
  end

  def child_ticket_actions
    action_list = ticket_actions_def
    webhook_action = action_list.index { |action| action[:name] == :trigger_webhook }
    action_list.delete_at(webhook_action + 1) if webhook_action
    action_list = action_list.reject!{|action| action[:name].in?(CHILD_REJECT_ACTION)}
    if Account.current.er_wf_cc_to?
      action_list = action_list.reject { |action| action[:name] == :add_a_cc }
      action_list.concat([{ name: :add_a_cc, value: t('cc_to'), domtype: :multiple_select, choices: cc_to_choices }])
    end
    [{ :name => -1, :value => t('click_to_select_action') },
     { :name => :add_watcher, :value => t('dispatch.add_watcher'), :domtype => :multiple_select,
       choices: [[Va::Action::ASSIGNED_AGENT, t('admin.observer_rules.assigned_agent')]].concat(agents), unique_action: true },
     { name: -1, value: LINE_SEPARATOR },
     { name: :add_note, value: t('add_note'), domtype: :note, choices: note_agents, place_holder: 'Select agents', type: 0 },
     { name: :responder_id, value: t('ticket.assign_to_agent'), domtype: :dropdown, choices: [[-2, t('admin.observer_rules.event_performer')], none].concat(workspace_agents), unique_action: true },
     fetch_config('shared_entity_ticket_action_for', :send_email_to, options: { send_email_to_choices: send_email_to_choices, reply_emails: reply_emails })
    ].reject(&:blank?).concat(action_list)
  end

  def sr_source_field_meta
    custom_object_lookup = {}
    source_field_meta = create_lookup_field_meta_structure
    # Add sr_custom_fields to all meta keys
    source_field_meta.each do |key, value|
      value << SR_CUSTOM_FIELDS unless key.in?([CUSTOM_OBJECT, SERVICE_ITEM])
    end
    # Add specific fields to requester
    source_field_meta[REQUESTER] << REQUESTED_FOR
    # Process business objects
    business_objects.each do |business_object|
      bo_id = business_object.id
      lookup_key = bo_id.to_s
      new_entry = { bo_id: bo_id, value: [SR_CUSTOM_FIELDS] }
      custom_object_lookup[lookup_key] = new_entry
      source_field_meta[CUSTOM_OBJECT] << new_entry
    end
    source_field_meta
  end

  def task_source_field_meta
    source_field_meta = create_lookup_field_meta_structure
    # Add specific fields to respective meta keys
    field_mappings = {
      AGENT => [OWNER_ID],
      GROUP => [GROUP_ID]
    }
    field_mappings.each { |key, fields| source_field_meta[key].concat(fields) }
    source_field_meta
  end

  def tcpr_source_field_meta(module_type)
    source_field_meta = create_lookup_field_meta_structure
    # Add specific fields to respective meta keys
    field_mappings = {
      AGENT => [RESPONDER_ID, OWNER_ID, WF_DEPARTMENT_HEAD, WF_REPORTING_MANAGER],
      DEPARTMENT => [DEPARTMENT_ID],
      REQUESTER => [WF_DEPARTMENT_HEAD, WF_REPORTING_MANAGER],
      GROUP => [GROUP_ID]
    }
    field_mappings.each { |key, fields| source_field_meta[key].concat(fields) }
    # Process custom lookup fields
    custom_lookup_fields_data = fetch_module_custom_lookup_fields_data(module_type)
    custom_object_lookup = {}
    processed_combinations = Set.new
    custom_lookup_fields_data.each do |field_name, field_options|
      next unless field_options.is_a?(Hash)
      field_options = field_options.with_indifferent_access
      data_source_id = field_options[:data_source]
      next unless data_source_id
      lookup_name = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source_id.to_i]
      co_id = field_options[:bo_id]
      if co_id.present?
        combination_key = "#{co_id.to_i}_#{field_name}"
        next if processed_combinations.include?(combination_key)
        process_custom_object_field_meta(source_field_meta, custom_object_lookup, co_id, field_name)
        processed_combinations.add(combination_key)
      else
        process_regular_lookup_field(source_field_meta, lookup_name, field_name)
      end
    end
    source_field_meta
  end

  def create_lookup_field_meta_structure
    {
      ASSET => [],
      REQUESTER => [],
      AGENT => [],
      DEPARTMENT => [],
      SERVICE_ITEM => [],
      GROUP => [],
      CAB => [],
      LOCATION => [],
      CUSTOM_OBJECT => []
    }
  end

  def fetch_module_custom_lookup_fields_data(module_type)
    scoper = Workspace.current&.global_workspace? ? Account.current : Workspace.current
    cached_fields = fetch_cached_fields_for_module(scoper, module_type)
    return [] if cached_fields.nil?
    cached_fields.filter_map { |field| [field.name, field.field_options] if field.lookup_field? }
  end

  def fetch_cached_fields_for_module(scoper, module_type)
    case module_type
    when :ticket
      scoper&.active_ticket_fields_from_cache
    when :problem
      scoper&.problem_fields_from_cache
    when :change
      scoper&.change_fields_from_cache
    when :release
      scoper&.release_fields_from_cache
    end
  end

  def process_custom_object_field_meta(source_field_meta, custom_object_lookup, co_id, field_name)
    bo_id = co_id.to_i
    lookup_key = bo_id.to_s
    existing_entry = custom_object_lookup[lookup_key]
    if existing_entry
      add_field_to_existing_custom_object(existing_entry, field_name)
    else
      create_new_custom_object_entry(source_field_meta, custom_object_lookup, bo_id, field_name, lookup_key)
    end
  end

  def add_field_to_existing_custom_object(custom_object_entry, field_name)
    return if custom_object_entry[:value].include?(field_name)
    custom_object_entry[:value] << field_name
  end

  def create_new_custom_object_entry(source_field_meta, custom_object_lookup, bo_id, field_name, lookup_key)
    return if custom_object_lookup[lookup_key]
    new_entry = { bo_id: bo_id, value: [field_name] }
    custom_object_lookup[lookup_key] = new_entry
    source_field_meta[CUSTOM_OBJECT] << new_entry
  end

  def process_regular_lookup_field(source_field_meta, lookup_name, field_name)
    return unless lookup_name
    meta_key = lookup_name.to_s.singularize.to_s
    case meta_key
    when ALL_USER
      source_field_meta[REQUESTER] << field_name
    else
      return unless source_field_meta[meta_key]
      source_field_meta[meta_key] << field_name
    end
  end

  def note_agents
    account_agents = current_account.users.select("id,name,email, string_uc02").where("helpdesk_agent = 1 AND email <> ''")
    @note_agents = account_agents.collect{ |au| [au.name+" <"+au.email+">", au.name]}
  end

  def approvers_choices
    approver_choices_values = []
    approver_choices_values << [Va::Action::DEPARTMENT_HEAD, msp_content_change("itil.departments.department_head"), 'const'] if WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('add_department_head_placeholder?')
    approver_choices_values << [Va::Action::REPORTING_MANAGER, t("user.reporting_manager"), 'const']
    approver_choices_values.unshift([Va::Action::IMPACTED_SERVICES_OWNERS, t('js_translations.workflows.owners_of_impacted_services'), 'const'], [-1, LINE_SEPARATOR]) if module_type.eql?(:change) && !Account.current.itam_powered_from_device42?
    approver_choices_values.concat(agents.map { |ag| ag + ['agent'] }) unless Account.current.parallel_approvals?
    module_type.eql?(:change) ? approver_choices_values.unshift([-1, LINE_SEPARATOR]) : approver_choices_values
  end

   def send_email_to_choices
    fetch_config('send_email_to_choices')
   end

  def cc_to_choices
    send_email_to_choices.dup.reject { |action, _| [Va::Action::ALL_CC_USERS, Va::Action::TKT_CC_USERS, Va::Action::REPLY_CC_USERS].include?(action) }
  end

  def send_email_to_choices_changes
    choices = [
      [Va::Action::OWNER, t("sla_policy.assigned_agent")],
      [Va::Action::REQUESTER, t("admin.workflow.dialog.requester")]
    ]
    choices << [Va::Action::IMPACTED_SERVICES_OWNERS, I18n.t('js_translations.workflows.owners_of_impacted_services')] unless Account.current.itam_powered_from_device42?
    choices
  end

  def add_sharer_choices
    sharer_choices = fetch_config('sharer_choices').unshift(lookup_choices)
    sharer_choices.concat(agents)
  end

  def reply_emails
    @reply_emails ||= fetch_config('reply_emails')
  end

  def change_approver_choices
    cab_approval_choices.concat(approvers_choices)
  end

  def groups
    @groups ||= WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: Workspace.current, runtime_scope: runtime_scope).call.collect { |grp| [grp.id, CGI.unescapeHTML(grp.name)] }
  end

  def agents # fetches all agents in the account.
    @agents ||= all_agents_records.collect { |au| [au.user_id, au.user.name] }
  end

  def all_agents_records
    @all_agent_records ||= current_account.agents_from_cache
  end

  def workspace_agents # fetches workspace specific agents.
    @workspace_agents ||= WorkspaceStrategies::Scoper::Base.new(mod: :agents_from_cache, workspace: Workspace.current, runtime_scope: runtime_scope).call.collect { |au| [au.user_id, au.user.name] }
  end

  def approval_options
    @appoval_options ||= fetch_config('approval_options')
  end

  def ticket_statuses
    @ticket_statuses ||= Helpdesk::TicketStatus.status_names(current_account)
  end

  def ticket_sources
    @ticket_sources ||= Helpdesk::TicketSource.active_source_choices_by_id(current_account)
  end 

  def ticket_priorities
    @ticket_priorities ||= TicketConstants.priority_list.sort
  end

  def ticket_impacts
    @ticket_impacts ||= TicketConstants.impact_list.sort
  end

  def ticket_urgencies
    @ticket_urgencies ||= TicketConstants.urgency_list.sort
  end

  def ticket_types
    @ticket_types ||= begin
      Workspace.ticket_types(Workspace.current).collect { |ch| [ch.value, I18n.t(ch.value.gsub(' ', '_').downcase)] }
    end
  end

  def ticket_types_for_action
    @ticket_types_for_action ||= ticket_types
  end

  def ticket_fields_custom_label
    @default_fields_custom_label ||= Helpdesk::TicketField.customised_labels_for_default_fields
  end

  def any_group
    @any_group ||= ['--'.freeze, t('any_val.any_group')]
  end

  def alert_severities
    @alert_severities ||= Ams::Constants.alert_severities
  end

  def alert_states
    @alert_states ||= Ams::Constants.alert_states
  end

  def catalog_items
    @catalog_items ||= fetch_config('catalog_items')
  end

  def itil_module_statuses
    entity_type = module_type.eql?(:task) ? task_parent_entity : module_type
    @itil_module_statuses ||= Itil::Status.statuses_list(current_account, "#{entity_type}").collect(&:reverse)
  end

  def itil_task_statuses
    @itil_task_statuses ||= Account.current.task_statuses_from_cache(task_parent_entity.to_sym).map { |task_status| [task_status.id.to_i, task_status.value] }
  end

  def assigned_agent
    @assigned_agent ||= [0, t('admin.observer_rules.assigned_agent')]
  end

  def none
    @none ||= [''.freeze, t('none')]
  end

  def any
    @any ||= ['--'.freeze, t('any_val.any') ]
  end

  def any_status
    @any_status ||=  ['--'.freeze, t('any_val.any_status')]
  end

  def any_source
    @any_source ||= ['--'.freeze, t('observer_events.any_source')]
  end 

  def assigned_group
    @assigned_group ||= [0, t('admin.observer_rules.assigned_group')]
  end

  # :nocov:
  # remove this unused function. The origin of this code is unknown and looks unused now
  def triple_dot
    @triple_dot ||= ["", "..."]
  end
  # :nocov:

  def reader_choices
    choices = business_object_choices
    choices << {name: 'asset_fields', value: I18n.t('module_names.Assets')} if Account.current.features_included?(:cmdb)
    add_advanced_itam_reader_choices(choices) if Account.current.features_included?(:hardware_asset_management)
    choices
  end

  def add_advanced_itam_reader_choices(choices)
    choices.push({name: 'inventory_asset_fields', value: I18n.t('module_names.inventory_assets')}, {name: 'inventory_device_fields', value: I18n.t('module_names.inventory_devices')}, {name: 'inventory_resource_fields', value: I18n.t('module_names.inventory_resources')})
  end

  # Returns subflow choices organized by category
  # @return [Hash] Hash containing standard_types, business_objects, standard_objects, and dropdown_objects
  def subflow_choices
    fs_object_key = Workflow::SubflowDef::DATA_TYPES[:fs_object]
    {
      standard_type: build_standard_types,
      business_object: build_business_objects(fs_object_key),
      standard_object: build_standard_objects(fs_object_key),
      dropdown_field: build_dropdown_fields(fs_object_key)
    }
  end

  private

  # Builds standard type choices
  # @return [Array<Hash>] Array of standard type choices
  def build_standard_types
    [
      build_type_choice('string', 'js_translations.wf_expression.output_types.string', :string),
      build_type_choice('number', 'js_translations.wf_expression.output_types.number', :number),
      build_type_choice('boolean', 'js_translations.wf_expression.output_types.boolean', :boolean),
      build_type_choice('array', 'js_translations.wf_expression.output_types.array', :array),
      build_type_choice('object', 'js_translations.wf_expression.output_types.object', :object),
      build_type_choice('date', 'js_translations.wf_expression.output_types.date', :date),
      build_type_choice('date_time', 'js_translations.wf_expression.output_types.date_time', :date_time)
    ]
  end

  # Builds business object choices
  # @param fs_object_key [Integer] The key for fs_object data type
  # @return [Array<Hash>] Array of business object choices
  def build_business_objects(fs_object_key)
    business_object_choices.map do |obj|
      obj.merge(key: fs_object_key)
      obj.merge(build_auto_complete_field(obj[:name], obj[:name], obj[:value], :custom_object, :custom_object, obj[:name]))
    end
  end

  # Builds standard object choices
  # @param fs_object_key [Integer] The key for fs_object data type
  # @return [Array<Hash>] Array of standard object choices
  def build_standard_objects(fs_object_key)
    choices = [
      build_object_choice('requesters', 'module_names.Requester', fs_object_key, 'module_names.Requester'),
      build_object_choice('agents', 'module_names.Agent', fs_object_key, 'module_names.Agent'),
      build_object_choice('departments', 'module_names.Department', fs_object_key, 'module_names.Department'),
      build_object_choice('service_items', 'module_names.Service_Item', fs_object_key, 'module_names.Service_Item'),
      build_object_choice('groups', 'module_names.Group', fs_object_key, 'module_names.Group'),
      build_object_choice('locations', 'module_names.Location', fs_object_key, 'module_names.Location')
    ]
    choices.insert(0, build_object_choice('assets', 'module_names.Asset', fs_object_key, 'module_names.Asset')) unless Account.current.itam_powered_from_device42?
    choices << build_object_choice('cabs', 'module_names.CAB', fs_object_key, 'module_names.CAB') if module_type.to_sym == :change
    choices
  end

  # Builds dropdown object choices
  # @param fs_object_key [Integer] The key for fs_object data type
  # @return [Array<Hash>] Array of dropdown object choices
  def build_dropdown_fields(fs_object_key)
    if %i[ticket change problem release].include?(module_type.to_sym)
      [
        module_fields(module_type).merge(key: fs_object_key)
      ]
    elsif module_type.to_sym == :task && Account.current.er_wf_fs_objects_tasks?
      [
        task_parent_fields.merge(key: fs_object_key),
        task_form_fields.merge(key: fs_object_key)
      ]
    end
  end

  # Builds a type choice hash
  # @param name [String] The name of the type
  # @param translation_key [String] The translation key
  # @param data_type [Symbol] The data type symbol
  # @return [Hash] The type choice hash
  def build_type_choice(name, translation_key, data_type)
    {
      name: name,
      value: I18n.t(translation_key),
      key: Workflow::SubflowDef::DATA_TYPES[data_type]
    }
  end

  # Builds an object choice hash
  # @param name [String] The name of the object
  # @param translation_key [String] The translation key
  # @param key [Integer] The key value
  # @return [Hash] The object choice hash
  def build_object_choice(name, translation_key, key, label)
    base_data = build_auto_complete_field(name, I18n.t('id'), label, name.singularize.to_sym, :detailed)
    base_data.merge!({
      name: name,
      value: I18n.t(translation_key),
      key: key,
      label: I18n.t(translation_key)
    })
    base_data
  end

  def task_parent_fields
    module_type = task_parent_entity.to_sym
    source_res = module_fields(module_type)
    source_res[:name] = "#{module_type}_fields"
    source_res[:label] = I18n.t("admin.placeholders.#{module_type}_fields")
    source_res
  end

  def task_form_fields
    selected_fields = Account.current.task_fields_from_cache(task_parent_entity.to_sym).select do |field|
      ((field.dom_type.eql?('dropdown') || field.dom_type.eql?('dropdown_blank')) && !DROP_DOWN_EXCLUDE_FIELDS.include?(field.field_type)) && field.choices.present?
    end
    field_arr = populate_dropdown_meta(selected_fields)
    source_res = {
      name: "task_fields",
      id: nil,
      label: I18n.t("admin.placeholders.task_fields")
    }
    source_res[:fields] = field_arr unless field_arr.empty?
    source_res
  end

  def module_fields(module_type)
    dropdown_source = DROP_DOWN_SOURCE.select { |entry| entry[:name] == module_type.to_sym }&.first
    return { name: "#{module_type}_fields", id: nil, label: I18n.t("admin.placeholders.#{module_type}_fields") } if dropdown_source.nil?
    source_res = {
      name: "#{dropdown_source[:name]}_fields",
      id: dropdown_source[:id],
      label: I18n.t("admin.placeholders.#{dropdown_source[:name]}_fields")
    }
    all_fields = dropdown_source[:name].eql?(:ticket) ? Workspace.current.active_ticket_fields_from_cache : Workspace.current.safe_send("#{dropdown_source[:name]}_fields_from_cache")
    selected_fields = all_fields.select do |field|
      ((field.dom_type.eql?('dropdown') || field.dom_type.eql?('dropdown_blank') || field.name.eql?('ticket_type')) && !DROP_DOWN_EXCLUDE_FIELDS.include?(field.field_type))
    end
    field_arr = populate_dropdown_meta(selected_fields)
    source_res[:fields] = field_arr unless field_arr.empty?
    source_res
  end

  def populate_dropdown_meta(fields)
    field_arr = []
    fields.try(:each) do |field|
      if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
        field_meta = BusinessObjectBlueprint.render_as_json(field, view: :id_name_label_view)
        next if field_meta.nil?
        field_meta[:nested_rules] = subflow_nested_fields(field)
        field_meta[:dom_type] = FIELD_TYPES[:section]
        field_meta[:type] = FIELD_TYPES[:section]
        field_arr << field_meta.as_json
      else
        field_meta = BusinessObjectBlueprint.render_as_json(field, view: :tpcr_dropdown_api)
        next if field_meta.nil?
        field_meta[:dom_type] = FIELD_TYPES[:dropdown]
        field_meta[:type] = FIELD_TYPES[:dropdown]
        field_arr << field_meta.as_json
      end
    end
    field_arr
  end

  def business_object_choices
    if Account.current.old_sandbox? && Workspace.current.global_workspace?
      []
    else
      business_objects.map { |obj| { name: obj.id, value: obj.title } }
    end
  end

  def business_objects
    Workspace.current.business_objects
  end

  def add_fr_actions(actions_hash)
    date_field_list = [["{{current_date_time}}", I18n.t("admin.placeholders.current_date_and_time")]]
    user_field_list = [
        {id: '', text: '...'},
        {id: :owner, text: I18n.t("admin.workflow.forms.freshrelease.#{module_type}_agent")},
        {id: :requester, text: I18n.t("admin.workflow.forms.freshrelease.#{module_type}_requester")}
      ]
    Workspace.current.safe_send("#{module_type}_fields_from_cache").each do |f|
      if f.dom_type == "date"
        name = f.is_default_field? ? f.name : f.name[0..f.name.rindex('_') - 1]
        date_field_list << ["{{#{module_type}.#{name}}}", f.label]
      end
    end
    choices_hash = {date_field_list: date_field_list, user_field_list: user_field_list}
    actions_hash.concat([{ name: -1, value: LINE_SEPARATOR },
                         {name: "add_fr_project", value: fr_translate('admin.workflow.forms.freshrelease.create_project'),
                          domtype: "fr_project", choices: choices_hash, type: 0},
                         {name: "add_fr_task", value: fr_translate('admin.workflow.forms.freshrelease.create_task'),
                          domtype: "fr_task", choices: choices_hash, type: 0}])
    actions_hash
  end

  def add_doc_generation_actions(actions_hash)
    return unless !Account.current.old_sandbox? && !Workspace.current.global_workspace? && module_type.eql?(:ticket) && !@workflow.scheduled?
    actions_hash.concat([{ name: -1, value: LINE_SEPARATOR },
    { name: :generate_document, value: I18n.t("js_translations.workflows.doc_gen.generate_and_send_document_for"),
      domtype: :autocomplete_multiple_select, data_url: fetch_catalog_items_catalog_items_path, choices: []}])
    actions_hash
  end

  def add_custom_events(event_hash)
    special_cases = [any, none]
    nested_special_cases = [any, none]
    cf = Workspace.current.safe_send("#{module_type}_fields_from_cache").select { |field| !field.is_default_field? && EXCLUDED_FIELD_TYPES.exclude?(field.field_type) && field.field_type != 'nested_child' && !field.deleted }
    unless cf.blank?
      event_hash.push({ name: -1, value: LINE_SEPARATOR })
      cf.each do |field|
        if field.dom_type.in?(UPDATED_DOM_TYPE) || ((module_type.eql?(:ticket) || module_type.eql?(:change)) && field.all_multi_select_field?)
          value = RailsFullSanitizer.sanitize("#{field.translated_label} #{t('event.updated')}")
          choices = nil
          type = 0
        else
          value = RailsFullSanitizer.sanitize("#{field.translated_label} #{field.field_type.eql?("custom_checkbox") ? t('event.is') : t('event.updated')}")
          choices = (module_type == :ticket) ? ticket_choices(field, special_cases, nested_special_cases) : itil_choices(field, special_cases, nested_special_cases)
          type = field.field_type.eql?("custom_checkbox".freeze) ? 1 : 2
        end
        field_data = { name: (module_type == :ticket) ? ticket_fields_name(field) : itil_fields_name(field),
          value: value, field_type: field.field_type, domtype: (module_type == :ticket) ? ticket_fields_domtype(field) : itil_fields_domtype(field),
          choices: choices, nested_fields: nested_fields_by_dbname(field), type: type }
        field_data[:data_source] = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] if field.lookup_field?
        field_data[:state] = field.state if module_type.eql?(:ticket)
        field_data.merge!({choices: [], data_url: LookupFields::Constants::LOOKUP_LINK, getter: 'lookup_field', data_search_name: field.name}) if (module_type.eql?(:ticket) || module_type.eql?(:change)) && field.lookup_field?
        event_hash.push(field_data)
      end
    end
    event_hash
  end

  def nested_fields_by_dbname field
    nestedfields = { subcategory: "", items: "" }
    if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
      nested_field = field.is_a?(Helpdesk::TicketField) ? :nested_ticket_fields : :nested_fields
      field.send(nested_field).each do |field|
        nestedfields[(field.level == 2) ? :subcategory : :items] = 
            { name: (module_type == :ticket) ? (field.flexifield_def_entry&.flexifield_name || field.prefered_ff_col) : field.column_name, label: RailsFullSanitizer.sanitize(field.label) }
      end
    end
    nestedfields
  end

  def add_custom_filters filter_hash
    special_case = [none]
    nested_special_case = [any, none]
    cf = fetch_custom_fields
    return filter_hash if cf.blank?
    filter_hash.push({ name: -1, value: LINE_SEPARATOR })
    cf.each do |field|
      if MULTI_SELECT_MODULES.include?(module_type) && field.multi_select_field?
        dom_type = field.dom_type
        choices = msf_choices(field)
      elsif field.all_lookup_field?
        choices = []
      else
        dom_type = (module_type == :ticket) ? ticket_fields_domtype(field) : itil_fields_domtype(field)
        choices = (module_type == :ticket) ? ticket_choices(field, special_case, nested_special_case) : itil_choices(field, special_case, nested_special_case)
      end
      cond_data = {
          name: field.name, value: RailsFullSanitizer.sanitize(field.translated_label), field_type: field.field_type,
          domtype: dom_type, choices: choices, action: :set_custom_field, nested_fields: nested_fields(field),
          operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(field.field_type, "text".freeze)
      }
      cond_data[:state] = field.state if module_type.eql?(:ticket)
      col = MS_MODULE_COL[module_type]
      cond_data[:effective_domtype] = effective_domtype(field)
      if MULTI_SELECT_MODULES.include?(module_type) && field.all_multi_select_field?
        cond_data[:getter] = 'multi_select_fields'
        cond_data[:name] = field.prefered_ff_col
        cond_data[:field_name] = field.name
      end
      cond_data.merge!({domtype: 'autocomplete_multiple_select', data_url: LookupFields::Constants::LOOKUP_LINK, data_search_name: field.name, data_source: LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] }) if (module_type.eql?(:ticket) || module_type.eql?(:change)) && field.all_lookup_field?
      cond_data.merge!({name: field.prefered_ff_col, getter: 'lookup_fields'}) if (module_type.eql?(:ticket) || module_type.eql?(:change)) && field.lookup_field?
      filter_hash.push(cond_data)
    end
  end

  def subflow_nested_fields(field)
    nested_field = field.is_a?(Helpdesk::TicketField) ? :nested_ticket_fields : :nested_fields
    nested_arr = []
    field.send(nested_field).each do |field|
      nested_arr << {"name": field["name"], "value": "", "column_name": field["name"] }
    end
    nested_arr
  end

  def associated_entities
    entities = {}

    if Account.current.features_included?(:cmdb)
      entities[:ticket] ||= {}
      entities[:ticket][:config_items] = I18n.t('admin.workflow.associated_entities.assets')
    end

    if Account.current.er_wf_loop_assoc_entities?
      entities.deep_merge!(
        ticket: {
          minor_tickets: I18n.t('admin.workflow.associated_entities.child_tickets'),
          successor_tickets: I18n.t('admin.workflow.associated_entities.successor_tickets'),
          itil_tasks: I18n.t('admin.workflow.associated_entities.tasks'),
          itil_changes: I18n.t('admin.workflow.associated_entities.ticket.change'),
          itil_change_causes: I18n.t('admin.workflow.associated_entities.ticket.change_causes'),
        },
        change: {
          tickets: I18n.t('admin.workflow.associated_entities.change.tickets'),
          itil_problems: I18n.t('admin.workflow.dialog.problems'),
          tickets_caused: I18n.t('admin.workflow.associated_entities.change.tickets_caused'),
        },
        problem: {
          itil_changes: I18n.t('admin.workflow.dialog.changes'),
          tickets: I18n.t('admin.workflow.dialog.tickets')
        },
        release: {
          itil_changes: I18n.t('admin.workflow.dialog.changes')
        }
      )
    end

    entities
  end

  # Builds nested fields configuration
  # @param field [Object] The field object containing field properties
  # @param input [Hash] The input hash containing the input values
  # @return [Hash] Nested fields configuration hash
  def nested_fields(field, input = nil)
    nestedfields = { subcategory: "", items: "" }
    if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
      nested_field = field.is_a?(Helpdesk::TicketField) ? :nested_ticket_fields : :nested_fields
      field.send(nested_field).each do |field|
        field_name = input.present? ? "#{input[:key]}.#{field.field_name}" : field.field_name
        nestedfields[(field.level == 2) ? :subcategory : :items] = 
            { name: field_name, label: RailsFullSanitizer.sanitize(field.label) }
      end
    end
    nestedfields
  end

  def add_ticket_state_filters
    # operatortype should not be named hours for a count type.. need to change
    [
      { name: :inbound_count, value: CustomTranslate.by_strategy('ticket.inbound_count'), domtype: :number,
        operatortype: :hours },
      { name: :outbound_count, value: I18n.t('ticket.outbound_count'), domtype: :number,
        operatortype: :hours }
    ]
  end

  # Update get_requester_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def add_contact_filters(filter_hash, contact)
    @job_title_choices ||= fetch_config('job_titles')
    @locations ||= fetch_config('locations')
    @wf_requester_groups_choices ||= fetch_config('requester_group_choices')
    filter_hash[contact] = [
      { name: :email, value: CustomTranslate.by_strategy("#{contact}_email"), domtype: :autocomplete,
        data_url: search_autocomplete_requesters_path, operatortype: :email },
      { name: :name, value: CustomTranslate.by_strategy("#{contact}_name"), domtype: :text,
        operatortype: :text },
      { name: :job_title, value: CustomTranslate.by_strategy("#{contact}_title"), place_holder: t('itil.requester_groups.job_title_select') }.merge(fetch_config('job_title_filter_options', @job_title_choices)),
      { name: :time_zone, value: CustomTranslate.by_strategy("#{contact}_time_zone"), domtype: :dropdown,
        choices: Va::Constants::AVAILABLE_TIMEZONES, operatortype: :multi_select_choicelist,
        condition: multi_timezone_account? },
      { name: :language, value: CustomTranslate.by_strategy("#{contact}_language"), domtype: :dropdown,
        choices: Va::Constants::AVAILABLE_LOCALES, operatortype: :multi_select_choicelist,
        condition: multi_language_account? },
      { name: :location, value: CustomTranslate.by_strategy("automator.#{contact}_location"), place_holder: t('dispatch.add_locations') }.merge(fetch_config('location_filter_options', @locations)),
      { name: :dept_ids, value: (msp_enabled? ? t('company_name') : t('department_name')), operatortype: :multi_dropdown}.merge(dep_hash),
      { name: :reporting_manager_id, value: I18n.t('user.reporting_manager'), domtype: :dropdown, choices: [none, [-1, t('admin.workflow.type_to_search_users')]],
        operatortype: :multi_select_choicelist},
      {name: :wf_requester_groups, value: CustomTranslate.by_strategy('user.requester_group') }.merge(fetch_config('requester_group_filter_options', @wf_requester_groups_choices)),
      {name: :vip_user, value: CustomTranslate.by_strategy('itil.requesters.vip_user'), domtype: :checkbox, operatortype: :checkbox}
    ]
    filter_hash[contact].select { |filter| filter.fetch(:condition, true) unless filter.nil? }
    add_customer_custom_filters filter_hash[contact], :contact
  end

  def add_devops_item_filters(filter_hash)
    add_work_item_filters(filter_hash)
    add_pull_request_filters(filter_hash)
  end

  # Update get_work_item_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def add_work_item_filters(filter_hash)
    filter_hash[:work_item] = [
      { name: :wk_title, value: t('project.title'), domtype: :text, operatortype: :text },
      { name: :wk_status, value: t('js_translations.default_field_labels.Status'), domtype: :text, operatortype: :text },
      { name: :wk_type, value: t('js_translations.default_field_labels.Type'), domtype: :text, operatortype: :text },
      { name: :wk_project, value: t('js_translations.freshrelease.project_name'), domtype: :text, operatortype: :choicelist }
    ]
  end

  # Update get_pull_request_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def add_pull_request_filters(filter_hash)
    filter_hash[:pull_request] = [
      { name: :pr_source_branch, value: t('admin.workflow.pull_request.source_branch'), domtype: :text, operatortype: :choicelist },
      { name: :pr_destination_branch, value: t('admin.workflow.pull_request.destination_branch'), domtype: :text, operatortype: :choicelist },
      { name: :pr_title, value: t('project.title'), domtype: :text, operatortype: :text },
      { name: :pr_repository, value: t('admin.workflow.pull_request.repository'), domtype: :text, operatortype: :choicelist },
      { name: :pr_status, value: t('js_translations.default_field_labels.Status'), domtype: :text, operatortype: :text },
      { name: :ci_check_status, value: t('admin.workflow.ci_check.status'), domtype: :dropdown, choices: Va::Constants.ci_check_status, operatortype: :choicelist, unique_action: true }
    ]
  end

  # Update get_alert_labels method in lib/activities_log/transformers/modules/condition_nodes_transformer.rb
  # if any values updated here
  def add_alert_filters(filter_hash)
    filter_hash[:alert] = [
      { name: :resource, value: I18n.t('ticket.alert_fields.resource'), domtype: :text, operatortype: :text },
      { name: :metric_name, value: I18n.t('ticket.alert_fields.metric_name'), domtype: :text, operatortype: :text},
      { name: :integration_id, value: I18n.t('ticket.alert_fields.integration_name'), domtype: :autocomplete_multiple_select, operatortype: :multi_select_object_id, choices: [], data_url: Ams::Engine.routes.url_helpers.autocomplete_integrations_path },
      { name: :node, value: I18n.t('ticket.alert_fields.node'), domtype: :text, operatortype: :text},
      { name: :severity, value: I18n.t('ticket.alert_fields.severity'), domtype: :dropdown, choices: alert_severities, operatortype: :choicelist},
      { name: :subject, value: I18n.t('ticket.alert_fields.subject'), domtype: :text, operatortype: :text},
      { name: :state, value: I18n.t('ticket.alert_fields.state'), domtype: :dropdown, choices: alert_states, operatortype: :choicelist},
      { name: :metric_value, value: I18n.t('ticket.alert_fields.metric_value'), domtype: :text, operatortype: :text},
      # [].concat(agents) as _workflow.html.erb modifies the @agents var and adds the 'any' option to it which we don't need
      { name: :acknowledged_by_id, value: I18n.t('ticket.alert_fields.acknowledged_by'),  domtype: :dropdown, choices: [].concat(agents), operatortype: :multi_select_object_id },
      { name: :acknowledged, value: t('ticket.alert_fields.acknowledgement'), domtype: :text, operatortype: :action, effective_domtype: :text },
      { name: :alert_tags, value: I18n.t('ticket.alert_fields.tags'), domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, choices: [], data_url: Ams::Engine.routes.url_helpers.tags_path },
      { name: :description, value: I18n.t('ticket.alert_fields.description'), domtype: :text, operatortype: :text}
    ]
  end

  def associated_ci_events_def
    if Account.current.itam_powered_from_device42?
      [
        [:associated_d42_asset_added, :associated_inventory_asset_added, :label, nil, 0], # [reference, translation_label, ..]
        [:associated_d42_resource_added, :associated_inventory_resource_added, :label, nil, 0],
        [:associated_d42_device_added, :associated_inventory_device_added, :label, nil, 0],
        [:associated_d42_business_service_added, :associated_business_service_added, :label, nil, 0]
      ]
    else
      [[:associated_asset_added, :associated_asset_added, :label, nil, 0]]
    end
  end

  def common_filters
    return d42_entities_filter_defs if Account.current.itam_powered_from_device42?
    filters = []
    return filters if Workspace.current.global_workspace?
    ci_url = (Account.current.is_sandbox? && !Account.current.sandbox_assets?) ? '' : itil_dialog_search_cmdb_items_path
    filters << {name: :associated_asset_ids, value: t('ticket.associated_assets'),
      domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, choices: [], data_url: ci_url } if Account.current.features_included?(:cmdb)
    filters
  end

  def impacted_service_filter
    return impacted_business_service_filter_def if Account.current.itam_powered_from_device42?
    ci_url = (Account.current.is_sandbox? && !Account.current.sandbox_assets?) ? '' : itil_dialog_search_cmdb_items_path({ci_type: Account.current.ci_types.services.id })
    [{ name: :impacted_service_ids, value: t('itil.change.associated_impacted_services'), domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, choices: [], data_url: ci_url }]
  end

  def add_user_readers(contact)
    choices = {
        email: t("#{contact}_email"),
        name: t("#{contact}_name"),
        job_title: t("#{contact}_title"),
        time_zone: t("#{contact}_time_zone"),
        language: t("#{contact}_language"),
        location: t("automator.#{contact}_location"),
        reporting_manager_id: I18n.t('user.reporting_manager')
      }
    user_filter = {
      label: t("admin.workflow.placeholders.#{contact}_fields"),
      name: :"#{contact}_fields",
      choices: choices,
      domtype:{
        DROPDOWN: %w(time_zone language),
        TEXT: %w(name job_title),
        NUMBER:[],
        AUTO_COMPLETE: BO_USER_AUTOCOMPLETE,
        RELATIONSHIP: BO_USER_AUTOCOMPLETE,
        SECTION: []
      },
      source: {
        REQUESTER => %w[name reporting_manager_id],
        LOCATION => %w[location]
      }
    }
    user_filter
  end

  def add_customer_custom_filters filter_hash, type
    special_case = [none]
    cf = current_account.send("#{type}_form").send("custom_#{type}_fields")
    return filter_hash if cf.blank?
    cf.each do |field|
      filter_hash.push({
        name: field.name,
        value: RailsFullSanitizer.sanitize(field.label),
        field_type: field.field_type,
        domtype: field.dom_type,
        choices: special_case + field.custom_field_choices.collect { |c| [c.value, c.value ] },
        action: "set_custom_field".freeze, # "set_custom_field".freeze check it
        operatortype: Va::Constants::CF_WF_CUSTOMER_TYPES.fetch(field.field_type.to_s, "text")
      })
      filter_hash.last[:effective_domtype] = field.dom_type if field.dom_type.eql?(:date)
    end
  end

  def add_user_custom_filters(reader_hash, requested_for_reader_hash)
    cust_field = Account.current.contact_form.all_custom_contact_fields
    return {} unless cust_field.present?
    cust_field.each do |field|
      if USER_CUSTOM_TEXT_DOM.include?(field.field_type)
        reader_hash[:domtype][BO_DOM_TYPE[:custom_text]].push(field.name)
        requested_for_reader_hash[:domtype][BO_DOM_TYPE[:custom_text]].push(field.name)
      elsif reader_hash[:domtype][BO_DOM_TYPE[field.field_type.to_sym]]
        reader_hash[:domtype][BO_DOM_TYPE[field.field_type.to_sym]].push(field.name)
        requested_for_reader_hash[:domtype][BO_DOM_TYPE[field.field_type.to_sym]].push(field.name)
      end
    end
    custom_fields = {}.tap { |hsh| cust_field.each { |field| hsh[field[:name]] = RailsFullSanitizer.sanitize(field[:label]) } }
    reader_hash[:choices].merge!(custom_fields)
    requested_for_reader_hash[:choices].merge!(custom_fields)
  end

  def add_custom_fields_reader(reader_hash, mod)
    cust_field = safe_send("#{mod}_reader_custom_fields")
    return reader_hash unless cust_field.present?
    custom_fields = {}.tap { |hsh| cust_field.each { |field| hsh[field.name] = RailsFullSanitizer.sanitize(field.label) } }
    cust_field.each do |field|
      if field.field_type == 'custom_paragraph'
        reader_hash[:domtype][BO_DOM_TYPE[:custom_text]].push(field.name)
      elsif field.field_type.eql?('custom_date')
        reader_hash[:domtype][BO_DOM_TYPE[:custom_date]].push(field.name)
      elsif Account.current.custom_lookup_supported_for?(mod) && field.try(:bo_lookup?)
        reader_hash[:domtype][:NUMBER].push(field.name)
      elsif reader_hash[:domtype][BO_DOM_TYPE[field.field_type.to_sym]]
        (Account.current.co_lookup_field_type? && BO_DOM_TYPE[field.field_type.to_sym].eql?(:AUTO_COMPLETE)) ? reader_hash[:domtype][:RELATIONSHIP].push(field.name) : reader_hash[:domtype][BO_DOM_TYPE[field.field_type.to_sym]].push(field.name) # need to be handled in constants after migration
      end
    end
    reader_hash[:choices].merge!(custom_fields)
  end

  def add_custom_actions action_hash
    special_case = [none]
    nested_special_case = [none]
    cf = fetch_custom_fields
    column = MS_MODULE_COL[module_type&.to_sym]
    unless cf.blank?
      action_hash.push({ name: -1, value: LINE_SEPARATOR
                           })
      cf.each do |field|
        # In MSP release - 1, we're hidding the local entities(location, department, requesters, all users) lookup action.
        # in later msp releases, once we made changes related to execution logic, we can remove this.
        next if fetch_config('lookup_restriction?', field)
        if MULTI_SELECT_MODULES.include?(module_type) && field.multi_select_field?
          dom_type = :multiple_select
          choices = msf_choices(field)
        elsif field.all_lookup_field?
          choices = []
        else
          dom_type = (module_type == :ticket) ? ticket_fields_domtype(field) : itil_fields_domtype(field)
          choices = (module_type == :ticket) ? ticket_choices(field, special_case, nested_special_case) : itil_choices(field, special_case, nested_special_case)
        end
        action_data = {
            name: field.name,
            field_type: field.field_type,
            value: I18n.t('set_field_label_as', custom_field_name: RailsFullSanitizer.sanitize(field.translated_label)),
            domtype: dom_type,
            choices: choices,
            action: "set_custom_field".freeze,
            handler: (module_type == :ticket) ? ticket_actions_handler(field) : itil_actions_handler(field),
            nested_fields: nested_fields(field),
            unique_action: true
        }
        action_data[:state] = field.state if module_type.eql?(:ticket)
        if MULTI_SELECT_MODULES.include?(module_type) && field.all_multi_select_field?
          action_data[:setter] = "update_to_ms"
          action_data[:name] = field.prefered_ff_col
        end
        action_data[:effective_domtype] = effective_domtype(field) if dom_type.eql?('date')
        action_data.merge!({domtype: 'autocomplete_multiple_select', data_url: LookupFields::Constants::LOOKUP_LINK, data_search_name: field.name, data_source: LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] }) if (module_type.eql?(:ticket) || module_type.eql?(:change)) && field.all_lookup_field?
        action_data.merge!({name: field.prefered_ff_col, setter: 'update_to_lf', domtype: 'dropdown_blank' }) if (module_type.eql?(:ticket) || module_type.eql?(:change)) && field.lookup_field?
        action_hash.push(action_data)
      end
      add_multi_select_actions(action_hash) if MULTI_SELECT_MODULES.include?(module_type)
    end
  end

  def add_multi_select_actions(action_hash)
    msf_list = Workspace.current.safe_send("memoized_all_#{module_type}_multi_select_fields").values
    return if msf_list.blank?
    msf_list.each do |field|
      # In MSP release - 1, we're hidding the local entities(location, department, requesters, all users) lookup action.
      # in later msp releases, once we made changes related to execution logic, we can remove this.
      next if fetch_config('lookup_restriction?', field)

      %I(add remove).each do |msf_action|
        translated_key = msf_action.eql?(:add) ? 'add_option_to_ms' : 'remove_option_from_ms'
        setter_val = msf_action.eql?(:add) ? 'add_to_ms' : 'remove_from_ms'
        msf_add_data = {name: "#{MULTISELECT_ACTION_NAMES[msf_action]}___#{field.prefered_ff_col}", field_type: field.field_type, setter: setter_val, value: I18n.t(translated_key, custom_field_name: RailsFullSanitizer.sanitize(field.label)),
                          domtype: :multiple_select, choices: msf_choices(field), unique_action: true}
        msf_add_data[:state] = field.state if module_type.eql?(:ticket)
        msf_add_data.merge!({domtype: 'autocomplete_multiple_select', choices: [], data_url: LookupFields::Constants::LOOKUP_LINK, data_search_name: field.name, data_source: LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] }) if (module_type.eql?(:ticket) || module_type.eql?(:change)) && field.multi_lookup_field?
        action_hash.push(msf_add_data)
      end
    end
  end

  def orchestration_node_actions
    return [] unless @orch_apps_obj.present?
    orch_apps = []
    @orch_apps_obj[:installed_apps].each do |_key, app_hsh|
      app_config = { name: app_hsh['name'], value: app_hsh['display_name'], type: :app_actions, domtype: :dropdown,
        config: app_hsh['configs'], choices: app_hsh['actions'].map { |k, v|[k, v['name']] } }
      orch_apps.push(app_config)
    end
    non_installed_apps = @orch_apps_obj[:non_installed_apps]&.values
    return orch_apps unless non_installed_apps.present?
    orch_apps.push({ name: "-1", type: :app_actions, value: I18n.t("js_translations.workflow_apps.other_apps"), sep_label: true })
    non_installed_apps.each do |app_hsh|
      non_installed_details = { name: app_hsh['name'], value: app_hsh.dig("locale", "texts", "display_name"), type: :app_actions,
        extension_id: app_hsh['id'], category_id: 136, extension_url: "/admin/orchestration_center#" + app_hsh['id'] }
      orch_apps.push(non_installed_details)
    end
    return orch_apps
  end

  def ticket_actions_handler field
    (field.multi_select_field? || field.non_filterable_field? || field.all_lookup_field?) ? field.dom_type : (field.flexifield_def_entry&.flexifield_coltype || field.dom_type)
  end

  def itil_actions_handler field
    field.dom_type
  end

  def effective_domtype(field)
    return field.dom_type if !field.dom_type.eql?('date')
    return 'date_time' if [:problem, :release, :change].include?(module_type)
    # ToDo - older date fields possibly have blank field options. Temporarily added below line assign empty hash, we can remove this once all date field has some field options.
    field_options = field.field_options.blank? ? {} : field.field_options.with_indifferent_access
    return field.dom_type unless field_options.key?(:date_only)
    field_options.dig(:date_only) ? 'date' : 'date_time'
  end

  def fetch_custom_fields
    safe_send("#{module_type}_reader_custom_fields")
  end

  def ticket_reader_custom_fields
    Workspace.current.all_ticket_custom_fields.select { |field| field.is_a?(Helpdesk::TicketField) && field.field_type != 'custom_content' }
  end

  def ticket_loop_block_custom_fields
    Workspace.current.all_ticket_custom_fields.select { |field| field.is_a?(Helpdesk::TicketField) && MULTI_SELECT_FIELDS.include?(field.field_type) }
  end

  def change_loop_block_custom_fields
    Workspace.current.send("change_fields_from_cache").select { |field| MULTI_SELECT_FIELDS.include?(field.field_type) && !field.is_default_field? }
  end

  def task_reader_custom_fields
    Account.current.safe_send("#{task_parent_entity}_task_form").custom_fields
  end

  [:problem, :change, :release].each do |mod|
    define_method("#{mod}_reader_custom_fields") do
      Workspace.current.send("#{mod}_fields_from_cache").select { |field| !field.is_default_field? }
    end
  end

  def ticket_custom_fields
    Workspace.current.all_ticket_custom_fields.select { |field| field.is_a?(Helpdesk::TicketField) && EXCLUDED_FIELD_TYPES.exclude?(field.field_type) }
  end

  [:problem, :change, :release].each do |mod|
    define_method("#{mod}_custom_fields") do
      Workspace.current.send("#{mod}_fields_from_cache").select { |field| field.field_type != 'custom_date' && !field.is_default_field? }
    end
  end

  def mw_bw_condition
    [{ name: :wf_maintenance_window, value: field_label(:change_window), operatortype: :association, domtype: :text}, { name: :wf_blackout_window, value: I18n.t('js_translations.change_windows.workflow.overlapping_blackout_window'), operatortype: :choicelist, domtype: :dropdown, choices: [["true", I18n.t('true')]] }]
  end

  def add_category_action
    if current_account.features_included?(:default_category)
      c_field = category_field
      special_case = [none]
      { name: c_field.name, field_type: c_field.field_type, value: I18n.t('set_field_label_as', custom_field_name: RailsFullSanitizer.sanitize(c_field.label)),
          domtype: :nested_field, choices: c_field.nested_choices_with_special_case(special_case, true), action: :set_custom_field,
          handler: :dropdown, nested_fields: nested_fields(c_field), unique_action: true }
    end
  end  

  def add_category_event
    if current_account.features_included?(:default_category)
      #to be added
      special_case = [any, none]
      field = category_field
      [ field.name, :category_updated, :nested_field, field.nested_choices_with_special_case(special_case, true),
        2, {:nested_fields => nested_fields(field), field_type: field.field_type } ]
    end
  end

  def add_category_filter
    if current_account.features_included?(:default_category)
      field = category_field
      special_case = [any, none]
      { name: field.name, value: I18n.t('catalog.item.category'), field_type: field.field_type,
        domtype: :nested_field, choices: field.nested_choices_with_special_case(special_case, true), action: :set_custom_field,
        operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(field.field_type, "text"),
        nested_fields: nested_fields(field) }
    end
  end

  def category_field
    @category_field ||= Workspace.current.send("#{module_type}_fields_from_cache").detect { |field| field.field_type.eql?('default_category') }
  end

  def child_ticket_event
    if current_account.features_included?(:related_tickets)
      [ :child_ticket_added, :child_is_added, :label, [], 0 ]
    end
  end

  def business_hours_for_account
    bhrs = []
    if current_account.features_included?(:multiple_business_hours)
      account_bhs = Workspace.current.business_calendar.map { |bc| [bc.id, bc.name] }
      bhrs = account_bhs if account_bhs.size > 1
    end
    bhrs
  end

  def edit_subconditions_data(filter_data)
    if filter_data.present?
      filter_data.first[1].select { |f| f[:subconditions].present? }.each { |filter|
    # filter['subconditions'].keys might have deleted item ids
      catalog_items = fetch_config('all_catalog_items').where("catalog_items.id IN (?)", filter[:subconditions].keys)
      subconditions = Catalog::Item.custom_fields_with_date(current_account, catalog_items.ids)
      catalog_items.each do |catalog_item|
        attributes = filter[:subconditions][catalog_item.id.to_s].each_with_object({}) do |cond, hash|
          hash[cond[:name]] = cond[:value]
        end
        load_itam_lookup_field_value_from_custom_field_params(catalog_item, catalog_item.all_lookup_fields, attributes)
        filtered_fields = (subconditions[catalog_item.id.to_s] || []).reject { |field| field.field_type == Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }
        filter_data_key = lookup_meta_data(filter[:subconditions][catalog_item.id.to_s], filtered_fields, catalog_item)
        subconditions[catalog_item.id.to_s] = {
          'edit_data' => filter_data_key,
          'choices' => add_itil_custom_filters(default_item_filters, catalog_item, filtered_fields, true)
        }
      end
      filter.merge!({"subconditions" => subconditions})
    }
    end
  end

  def lookup_meta_data(filter_data, fields, catalog_item)
    stage_choices = catalog_item.stage_names_by_key
    filter_data.each do |data|
      value = data[:value]
      data[:meta_data] = stage_choices if data[:name] == 'stage'
      next unless (data[:field_type] == 'custom_lookup_bigint' || data[:field_type] == "custom_multi_lookup") && value.present?
      field = fields.detect { |field| field.name == data[:name] }
      next if field.blank? || !field.all_lookup_field?
      data[:meta_data] = field.bo_lookup? ? bo_source_values(field.bo_id, value) : LookupFields::ViewHandler.get_datasource_value(field.data_source, value)
    end
    return filter_data
  end

  def default_item_filters
      [
            { name: :cost, value: t('catalog.item.cost'), place_holder: t('catalog.item.cost'), domtype: :number,
              operatortype: :numeric, field_type: :cost, sr_field_type: :number, catalog_item_field: true},
            { name: :delivery_time, value: t('catalog.category.item.estimated_delivery'), field_type: :delivery_time,
              place_holder: t('itil.hrs').downcase, operatortype: :numeric, domtype: :number, sr_field_type: :number, catalog_item_field: true },
            { name: "quantity", value: t('catalog.service_request.form.quantity'), domtype: :number,
              operatortype: :numeric, place_holder: t('catalog.service_request.form.quantity'), field_type: :quantity, sr_field_type: :number, catalog_item_field: true }
      ]
  end

  def custom_fields_list
    @custom_fields ||= Workspace.current.send("#{module_type}_fields_from_cache").select { |field| !field.is_default_field? && field.field_type != 'custom_date' }
  end

  def catalog_item_custom_fields
    item = current_account.catalog_items.active.find_by(id: params[:mod_id]) if params[:mod_id]
    return [] unless item
    add_itil_custom_filters(default_item_filters, item, item.all_custom_fields, true)
  end

  def application_user_custom_fields(application_id)
    filter_hash = []
    app = current_account.cmdb_applications.find_by(id: application_id) if application_id
    return filter_hash unless app&.user_usage_columns_fixed?
    build_application_user_filter_hash(filter_hash, application_id, app&.lookup_name)
  end

  def build_application_user_filter_hash(filter_hash, application_id, app_name)
    fields = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMNS_BY_APP_NAME[app_name]
    fields.each_with_index do |(column, data), index|
      column_name = data['column_name'][0..-4]
      filter = {
        id: "#{application_id}_#{index}",
        name: "#{column}_#{application_id}",
        getter: 'application_user_usage_field',
        value: t("export_data.fields.sam.application_user.saas_integration_fields.#{app_name.gsub(' ', '_').downcase}.#{column}"),
        domtype: data['choices'].present? ? :dropdown : Software::ApplicationUserConstants::WORKFLOW_DOM_TYPE_MAPPING[column_name],
        operatortype: data['choices'].present? ? :multi_select_choicelist : Software::ApplicationUserConstants::WORKFLOW_OPERATOR_TYPE_MAPPING[column_name],
        choices: data['choices'].present? ? data['choices'].map { |choice| [choice, choice] } : [],
        field_type: data['choices'].present? ? 'custom_dropdown' : Software::ApplicationUserConstants::WORKFLOW_DOM_TYPE_MAPPING[column_name],
        application_user_field: true
      }
      filter_hash.push(filter)
    end
    filter_hash
  end

  def build_application_lookup_hash(application_ids)
    apps = current_account.cmdb_applications.where("id IN (?)", application_ids)
    apps.map { |res| { id: res.id, value: res.name, config_name: res.config_name, source_names: res.source_names, can_show_usage_column: res.user_usage_columns_fixed?} }
  end

  def add_itil_custom_filters(filter_hash, item, fields = custom_fields_list, translate = false)
      filter_hash.concat([
        {
          name: :stage, value: I18n.t('catalog.item.stage'), choices: item.stage_names_by_key.to_a, domtype: :dropdown,
          operatortype: :multi_dropdown_operators, field_type: :stage, sr_field_type: :dropdown, catalog_item_field: true
        }
      ])
    special_case = [any, none]
    unless fields.blank?
      filter_hash.push({ :name => -1,:value => "---------------------"})
      fields.each do |field|
        filter_hash.push((field.lookup_field? || field.multi_lookup_field?) ? build_lookup_filter_hash(field, translate) : build_itil_filter_hash(field, special_case, translate))
      end
    end
    filter_hash
  end

  def build_lookup_filter_hash(field, translate = false)
    field_label = translate ? field.translated_label : RailsFullSanitizer.sanitize(field.label)
    {
        id: field.id, name: field.name, value: field_label, getter: "lookup_field",
        field_type: field.field_type, domtype: field.dom_type, choices: [[-1, t('admin.workflow.type_to_search')]], action: 'set_custom_field',
        operatortype: Va::Constants::CF_WF_OPERATOR_TYPES[field.field_type],
        data_source: field.bo_lookup? ? field.data_source : (LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] || LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[field.data_source]), catalog_item_field: field.is_a?(Catalog::ItemFormField)
    }.tap do |hash|
      hash[:field_options] = field.field_options  if LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY.key?(field.data_source)
    end
  end

  def build_itil_filter_hash(field, special_case, translate)
    translate = translate && field.is_a?(Catalog::ItemFormField)
    field_label = determine_field_label(field, translate)
    hash = {
      id: field.id,
      name: field.name,
      value: field_label,
      field_type: field.field_type,
      domtype: Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ? 'nested_field' : field.dom_type,
      choices: determine_choices(field, special_case, translate),
      action: 'set_custom_field',
      operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(field.field_type, 'text'),
      nested_fields: nested_fields(field),
      sr_field_type: effective_domtype(field),
      catalog_item_field: field.is_a?(Catalog::ItemFormField)
    }
    hash[:getter] = "multi_select_field" if field.multi_select_field?
    hash
  end

  def determine_choices(field, special_case, translate)
    if field.multi_select_field?
      field.picklist_values.collect do |choice|
        [choice.id, translate ? field.translate_choice_value(choice_value: choice.value) : choice.value]
      end
    elsif Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
      field.nested_choices_with_special_case(special_case, translate)
    else
      special_case + field.picklist_values.collect do |choice|
        [choice.value, translate ? field.translate_choice_value(choice_value: choice.value) : choice.value]
      end
    end
  end

  def determine_field_label(field, translate)
    translate ? field.translated_label : RailsFullSanitizer.sanitize(field.label)
  end

  def symbolize_all_keys(data, obj)
    data.symbolize_keys!
    wf_node_type = get_wf_node_type(obj.wf_node.to_i)
    data.each do |key, value|
      if value.is_a? Array
        value.each { |f|
          # Symbolizing keys for parser node only when f is a Hash since opening it for all nodes may allow non working formats in other nodes to work as well
          # Open it up for respective nodes as and when required
          next if wf_node_type == :parser && !f.is_a?(Hash)
          f.symbolize_keys!
          encrypt_webhook_password(f, obj, wf_node_type) if f[:name].eql?("trigger_webhook".freeze)
          set_nested_fields_data(f)
          set_task_custom_fields(f, data[:target].split("_").last.singularize) if f[:name].eql?('add_task'.freeze)
          if f[:subconditions].present?
            decode_subconditions(f)
          end
        }
      elsif symbolize_hash_value?(value, key, wf_node_type)
        value.deep_symbolize_keys!
        encrypt_webhook_password(value, obj, wf_node_type) if wf_node_type == :webrequest
      elsif Account.current.er_wf_orc_cred_fields? && value.is_a?(Hash) && wf_node_type == :orchestration && key == :params
        handle_password_attributes(obj, data)
      end
    end
  end

  def associated_asset_loop_block?(filter)
    Account.current.er_wf_loop_node? && filter[:parent_type]&.to_sym == :loop_block && filter[:field_type]&.to_sym == :associated_asset_ids
  end

  # Determines if a hash value needs deep symbolization during workflow data processing.
  # - For :webrequest nodes, only authentication hashes are processed
  # - For :for_loop and :do_while_loop nodes, all hash values are processed
  def symbolize_hash_value?(value, key, wf_node_type)
    return false unless value.is_a?(Hash)

    (wf_node_type == :webrequest && key == :authentication) || [:for_loop, :do_while_loop].include?(wf_node_type)
  end

  def decode_subconditions(hash)
    hash[:subconditions].each { |key,value|
      hash[:subconditions].delete(key) && next if value.blank?
      value.each do |sc|
        sc.symbolize_keys!
        sc[:nested_rules] = sc[:nested_rules].map(&:symbolize_keys!) if sc[:nested_rules]
      end
      hash[:subconditions][key] = value
    }
    hash.delete(:subconditions) if hash[:subconditions].blank?
  end

  def set_nested_fields_data(f)
        NESTED_EVENTS_SEPERATION.each do |field|
          f[field] = f[field].map(&:symbolize_keys!) unless f[field].nil?
        end
        unless f[:from_nested_rules].nil?
          f[:nested_rule] = []
          f[:from_nested_rules].each_with_index do |content, index|
            f[:nested_rule][index] = {
                                      :name => content[:name],
                                      :from => content[:value],
                                      :to => f[:to_nested_rules][index][:value]
                                    }
          end
        end  
  end

  def set_task_custom_fields(data, mod)
    data[:custom_field] = data.select { |key, _value| key.to_s.starts_with?('cf_') }
    date_fields = Account.current.task_fields_from_cache(mod).select { |field| field.custom && field.field_type.eql?(:custom_date) }.map(&:name)
    data[:custom_field] = data[:custom_field].keys.grep(/(_date$)/).each_with_object(data[:custom_field]) do |datefield, result|
      key = datefield.match(/(.+)_date$/)[1]
      next unless date_fields.include?(key)
      date = result[datefield].is_a?(Array) ? result[datefield][0] : result.delete(datefield)
      time = result[datefield].is_a?(Array) ? result.delete(datefield)[1] : ''
      result[key.to_sym] = parse_date(date, time)
    end
    data.reject! { |key, _value| key.to_s.starts_with?('cf_') }
  end

  def handle_password_attributes(obj, new_data)
    Rails.logger.info("handling password attributes: with previous data #{obj.inspect} and to be updated data: #{new_data.inspect} ")
    old_data = obj.data_was
    new_params = new_data.dig(:params)
    app_name = new_data.dig(:app_name)
    # Extract params once to avoid repeating the same lookup multiple times
    old_params = old_data&.dig(:params)
    return if old_params.blank?
    restore_password_if_missing(new_params, old_params, app_name)
  end

  def restore_password_if_missing(new_params, old_params, app_name)
    # if the password is empty, existing password in db will be restored based on the flag is_<key>_updated
    Rails.logger.info("restoring password : with existing params #{old_params.inspect} and to be updated params: #{new_params.inspect} and app_name #{app_name}")
    pwd_fields = Va::OrchestrationConstants::ORCH_FLOW_APP_PWDS[app_name]
    return if pwd_fields.blank?
    old_params_with_indifferent = old_params.with_indifferent_access
    new_params_with_indifferent = new_params.with_indifferent_access
    pwd_fields.each do |key|
      if app_name == 'powershell_-_orch'
        new_params[key] = old_params_with_indifferent[key] if old_params_with_indifferent[key].present? && new_params_with_indifferent[key].blank?
      elsif app_name == 'ssh_-_orch'
        updated_key = "is_#{key}_updated"
        new_params[key] = old_params_with_indifferent[key] if new_params_with_indifferent[key].blank? && new_params_with_indifferent.dig(updated_key) != 'true'
        new_params.delete(updated_key)
        new_params.delete(updated_key.to_sym)
      end
    end
  end

  def encrypt_webhook_password(action, obj, wf_node_type)
    from_action_data = obj.data_was
    to_action_data = action
    webhook_action = nil
    return if require_encryption?(wf_node_type, to_action_data)
    # for trigger webhook with apikey, :password will be assigned to value
    value = (wf_node_type == :webrequest) ? :auth_value : :password
    if to_action_data[value].blank?
      webhook_action = to_action_data
    else
      to_action_data[value] = encrypt(to_action_data[value])
    end
    return if obj.new_record? || webhook_action.nil?

    from_action_data[:actions].each do |action_data|
      if action_data[:name] == 'trigger_webhook'
          Rails.logger.info("Restoring password for trigger webhook actions #{webhook_action.inspect} with existing action in db #{action_data.inspect}")
          webhook_action[:password] = action_data[:password] if to_action_data.key?(:password) && to_action_data[:password].blank? && action_data[:password].present?
          # if :api_key is empty, then the previous value of api_key(in db) will be reassigned
          webhook_action[:api_key] = action_data[:api_key] if Account.current.er_wf_orc_cred_fields? && to_action_data.key?(:api_key) && to_action_data[:api_key].blank? && action_data[:api_key].present?
      end
    end
    webhook_action[value] = from_action_data[:authentication][value] if wf_node_type == :webrequest
  end

  def require_encryption?(wf_node_type, to_action_data)
    (wf_node_type == :action && (to_action_data[:need_authentication].blank? || (!Account.current.er_wf_orc_cred_fields? && to_action_data[:api_key].present?))) || (wf_node_type == :webrequest && AUTH_TYPES[to_action_data[:auth_type]] == 'no_auth')
  end

  def nested_choices_cab
    nested_choices = {}
    @cab_choices.each do |cab|
      nested_choices[cab.id] = cab.agents.select("users.id,users.name,users.#{User.last_name}").map{|a| [a.id, a.name]}
    end
    nested_choices
  end

  def edit_nested_fields_data(filter_data)
    #for nested fields, assigning name to be the category name since the name stored in db would be set_nested_fields
    if filter_data.present?
      filter_data[:actions].collect { |f| f[:name] = f[:category_name] if f[:category_name].present? }
    end
  end

  def format_task_custom_fields(filter_data)
    return if filter_data[:actions].nil?
    filter_data[:actions].each do |action|
      next unless action[:name].eql?('add_task')
      action[:custom_field].each do |key, value|
        action[:custom_field][key] = [account_date_format(Date.parse(value), 'date'), account_date_format(Time.parse(value), 'time')] if (value =~ CommonConstants::DATE_TIME_REGEX) == 0
      end
    end
  end

  def set_cc_to_config
    Account.current.er_wf_cc_to? ? { name: :add_a_cc, value: t('cc_to'), domtype: :multiple_select, choices: cc_to_choices.unshift(lookup_choices) } : { name: :add_a_cc, value: t('cc_to'), domtype: :single_email }
  end

  def send_approval_mail_change
    { name: :send_approval_mail, value: send_approval_mail_text, domtype: :dependent_multiselect,
      choices: change_approver_choices[1..-1].unshift(lookup_choices), unique_action: true, nested_choices: nested_choices_cab, approval_types: approval_choices,
      meta: approval_group_meta('change') }
  end

  def add_approver_data(filter_data)
    if filter_data[:target].eql?('change') || filter_data[:target].eql?('parent_change')
      filter_data[:actions].collect do  |data|
        send_email_to_data(data) if data[:name].to_sym == :send_email_to
        user_data(data) if data[:name].to_sym == :send_approval_mail
      end
    elsif module_type == :ticket || filter_data[:target].eql?('parent_ticket') || module_type == :asset
      filter_data[:actions].collect do |data|
        if data[:name].to_sym == :send_email_to
          if data[:email_to].is_a?(Hash)
            send_email_to_data(data)
          else
            data[:value] = data[:email_to].split(',')
            user_data(data)
          end
        elsif data[:name].to_sym == :send_approval_mail || data[:name].to_sym == :share_ticket_with
          user_data(data)
        end
      end
    else
      filter_data[:actions].collect { |f|
          f[:value] = f[:email_to].split(',') if f[:name].to_sym == :send_email_to
          user_data(f) if f[:name].to_sym == :send_email_to || f[:name].to_sym == :send_approval_mail || f[:name].to_sym == :share_ticket_with
        }
    end
  end

  def add_user_data(filter_data)
    type = filter_data.keys.first
     filter_data[type].collect { |f|
      if f[:name].to_sym == :wf_department_head || f[:name].to_sym == :wf_reporting_manager || f[:name].to_sym == :reporting_manager_id
        user_data(f)
      end
    }
  end

  def check_credential_node(filter_data, node_type)
    if node_type == :action
      filter_data[:actions].collect do  |data|
        if data[:name].to_sym == :trigger_webhook && from_credential?(data)
          data[:credential_display_name] = credential_valid?(data.dig(:credential_id)) ? data[:credential_display_name] : ''
        end
      end
    elsif node_type == :webrequest
      if from_credential?(filter_data)
        filter_data[:credential_display_name] = credential_valid?(filter_data.dig(:credential_id)) ? filter_data[:credential_display_name] : ''
      end
    end
  end

  def credential_valid?(cred_id)
    Account.current.itil_credentials.active_credentials.find_by(id: cred_id).present?
  end

  def from_credential?(cred_hash)
    cred_hash.dig(:credential_id).present? && !cred_hash.dig(:credential_id).eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL)
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def convert_uuid_to_emails(user_payload)
    return unless user_payload[:target] == 'ticket' or user_payload[:target] == 'change'
    user_payload[:actions].each do |data|
      is_add_fr_project = data[:name] == 'add_fr_project'
      is_add_fr_task = data[:name] == 'add_fr_task'
      next unless is_add_fr_project or is_add_fr_task
      members_uuids = data[:user_uuids] || []
      members_uuids << data[:owner_uuid] if Va::Action::USER_TYPES.exclude?(data[:owner_uuid])
      has_reporter_uuid_for_task = is_add_fr_task && Va::Action::USER_TYPES.exclude?(data[:reporter_uuid])
      members_uuids << data[:reporter_uuid] if has_reporter_uuid_for_task
      users_data = current_account.authorizations.includes(:user).where(uid: members_uuids).each_with_object({}) do |user, hash|
        hash[user.uid] = {uuid: user.uid, user_id: user.user.id, user_name: user.user.name} if user.user.pm_access?
      end
      data['reporter_details'] = users_data[data[:reporter_uuid]] || {}
      if Va::Action::USER_TYPES.include? data[:owner_uuid]
        data['owner_details'] = {}
      else
        data['owner_details'] = users_data[data[:owner_uuid]]
        users_data.delete(data[:owner_uuid])
      end
      data['user_details'] = users_data.values
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def send_email_to_data(data)
    presentable_format = Workflow::ModuleFactory.get_email_transformer(module_type).new(data, nil, nil, nil, format_type: :presentable).presentable_format
    data[:init_data] = presentable_format[:init_data]
    return data[:init_data]
  end

  def add_dependent_data_to_subflow_defs(object_data)
    return if object_data.blank?
    index = 0
    while index < object_data.length
      object = object_data[index]
      process_output_item(object, object_data, index)
      index += 1
    end
    object_data
  end

  def add_dependent_data_to_workflow_node(node)
    subflow_def = get_subflow_def(node)
    mappings = node.data[:mappings]
    resolvable_inputs = merge_mapping_with_data(subflow_def.input_data, mappings)
    node.data[:mappings] = add_dependent_data_to_subflow_defs(resolvable_inputs)
  end

  def get_subflow_def(node)
    subflow = node.node_mapping.workflow
    subflow.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:subflow])
  end

  def merge_mapping_with_data(mappings, data)
    # Combine values from mappings with their corresponding data types from data.
    data_by_key = data.index_by { |item| item[:key] }
    mappings.each do |mapping|
      key = mapping[:key]
      value = data_by_key[key]&.dig(:value)
      mapping[:value] = value
    end
    mappings
  end

  def process_output_item(output, output_data, index)
    return unless should_process_output?(output)
    begin
      output_data[index] = output.with_indifferent_access
      output = output_data[index]
      return if output[:fs_object].blank?
      object_type = output.dig(:fs_object, :name)
      output_value = output.dig(:value)
      output_key = output_value.dig(:name)
      value = output_value.dig(:value)
      process_sr_meta_values(output_value) if output_value.dig(:parent_value) == 'service_request_fields'
      return if value.blank? || value.to_i <= 0
      process_object_by_type(object_type, output_value, value, output_key)
    rescue => e
      Rails.logger.error("Error adding dependent data to subflow defs for #{object_type}: #{e.message}")
      output_data[index] = output
    end
  end

  def process_sr_meta_values(output)
    meta_hsh = {}
    item = current_account.catalog_items.find_by(id: output[:item_id])
    if item.present?
      item.fields.each { |field| sr_field_name(field, output[:field_id], meta_hsh) }
    else
      output[:item_id] = ''
    end
    output[:sr_meta_data] = meta_hsh
  end

  def should_process_output?(output)
    output[:type] == Workflow::SubflowDef::DATA_TYPES[:fs_object]
  end

  def process_object_by_type(object_type, output_value, value, output_key)
    case object_type
    when 'agents', 'requesters'
      add_agent_requester_data(output_value, value, output_key)
    when 'departments'
      add_department_data(output_value, value, output_key)
    when 'groups', 'cabs'
      add_group_data(output_value, value, output_key)
    when 'service_items'
      add_service_item_data(output_value, value, output_key)
    when 'assets'
      add_asset_data(output_value, value, output_key)
    when 'custom_objects'
      add_custom_object_data(output_value, value, output_key)
    end
  end

  def add_agent_requester_data(output, value, key)
     user_info = fetch_user_info([value])
     output[:meta_data] = { "#{key}" => { "#{value}" => user_info.first.dig(:name) } }
  end

  def add_department_data(output, value, key)
    departments_metadata = entity_metadata_for_record_ids(:departments, value, blueprint_options: { include_workspace_data: fetch_config('workspace_data') }).values
    output[:meta_data] = { "#{key}" => { "#{value}" => departments_metadata.first.dig(:name) } }
  end

  def add_group_data(output, value, key)
    groups_metadata = entity_metadata_for_record_ids(:groups, value, blueprint_options: { include_workspace_data: fetch_config('workspace_data') }).values
    output[:meta_data] = { "#{key}" => { "#{value}" => groups_metadata.first.dig(:name) } }
  end

  def add_service_item_data(output, value, key)
    service_item = Account.current.catalog_items.find(value)
    return unless service_item
    output[:meta_data] = { "#{key}" => { "#{value}" => service_item.name } }
  end

  def add_asset_data(output, value, key)
    asset = Account.current.config_items.find(value)
    return unless asset
    output[:meta_data] = { "#{key}" => { "#{value}" => asset.name } }
  end

  def add_custom_object_data(output, value, key)
    bo_id = output.dig(:evaluate_on)
    custom_object = Account.current.business_objects.find(bo_id)
    return unless custom_object
    lego_data = load_record_by_display_id(custom_object.lego_entity_id, value)
    return unless lego_data
    lego_entity = load_entity(custom_object.lego_entity_id)
    identity_field = lego_entity.form_options['fs_identity_fields'].to_s
    output[:meta_data] = { "#{key}" => { "#{value}" => lego_data.data[identity_field.to_sym] } }
  end

  def user_data(f)
    if f[:name].eql?('send_approval_mail') && !f[:meta].nil?
      values = f[:value].map(&:with_indifferent_access)
      user_ids = values.filter_map { |item| item[:value] if item[:type].eql?('user_data') || item[:type].eql?('cab_agents') }
    else
      user_ids = Array(f[:value]).flatten.filter_map { |id| id.to_i if id.to_i > 0 }
    end
    return if user_ids.blank?

    f[:init_data] = fetch_user_info(user_ids)
  end

  def add_a_cc_data(node_data)
    # Before the flag is enabled, the value key in the node_data hash contains a single email address as a string.
    # Once the flag is enabled, external_emails key will be used to store the email addresses.
    # so converting the value key to external_emails key when flag is enabled to support the backward compatability.
    node_data[:external_emails] = node_data.delete(:value) if node_data[:value].is_a?(String) && node_data[:value].match?(EMAIL_REGEX)
    user_ids = Array(node_data.dig(:value)).flatten.filter_map { |id| id.to_i if id.to_i > 0 }
    ag_ids = Array(node_data.dig(:ag_list)).map(&:to_i)
    rg_ids = Array(node_data.dig(:rg_list)).map(&:to_i)
    node_data[:init_data] = {
      user_info: fetch_user_info(user_ids),
      ag_list_info: fetch_agent_groups_info(ag_ids),
      rg_list_info: fetch_requester_groups_info(rg_ids)
    }
  end

  def fetch_user_info(user_ids)
    return [] if user_ids.blank?
    entity_metadata_for_record_ids(:all_users, user_ids, blueprint_options: { include_workspace_data: fetch_config('workspace_data') }).values
  end

  def fetch_requester_groups_info(rg_ids)
    return [] if rg_ids.blank?
    @rg_list = entity_metadata_for_record_ids(:requester_groups, rg_ids, additional_associations: [:requesters], blueprint_options: { include_workspace_data: "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize.fetch('workspace_data')}).values
    @rg_list.map { |rg| rg.merge(type: "requester_groups") }
  end

  def fetch_agent_groups_info(ag_ids)
    return [] if ag_ids.blank?
    @ag_list = Account.current.groups.where(id: ag_ids).collect do |ag|
      {
        id: ag.id,
        name: ag.name,
        type: "agent_groups"
      }
    end.index_by { |hsh| hsh[:id] }.values
    @ag_list
  end

  def add_department_names(filter_data)
    data = filter_data[:actions] || filter_data[:any] || filter_data[:all] || filter_data[:events]
    unless data.blank?
      data.collect { |f| 
        if f[:name].eql?("department_id".freeze) || f[:name].eql?('dept_ids'.freeze)
          if f[:value].present? && !f.key?(:parent_type)
            departments_metadata = entity_metadata_for_record_ids(:departments, f[:value], blueprint_options: { include_workspace_data: fetch_config('workspace_data') }).values
            departments = departments_metadata.map { |dept_data| [dept_data[:id], dept_data[:name]] }
            if f[:value].is_a?(Array)
              f[:department_name] = departments
            else
              department = departments.try(:first)
              f[:department_name] = department.try(:second)
            end
            f[:init_data] = departments_metadata
          else
            f[:department_name] = []
          end
        elsif f[:name].eql?('department_names'.freeze) && (f[:evaluate_on].eql?('requester'.freeze) || f[:evaluate_on].eql?('requested_for'.freeze)) && module_type.eql?(:ticket)
            departments = Account.current.departments.where(name: f[:value]).select(:id, :name)
            f[:department_name] = departments.map { |d| [d.id, d.name] }
            f[:name] = 'dept_ids'
            f[:value] = departments.ids
        elsif f[:name].eql?('department_id_value')
          department_ids = [f[:from], f[:to]]
          f[:init_data] = entity_metadata_for_record_ids(:departments, department_ids, blueprint_options: { include_workspace_data: fetch_config('workspace_data') }).values
        end
      }
    end
  end

  def add_location_and_requester_group_meta(filter_data)
    data = filter_data[:any] || filter_data[:all]
    return if data.blank?

    data.collect do |f|
      entity_name = case f[:name]
                      when 'location'
                        :locations
                      when 'wf_requester_groups'
                        :requester_groups
      end
      f[:init_data] = entity_metadata_for_record_ids(entity_name, f[:value], blueprint_options: { include_workspace_data: fetch_config('workspace_data') }).values if entity_name.present?
    end
  end

  def add_workspace_meta(filter_data)
    data = filter_data[:any] || filter_data[:all]
    return if data.blank?

    data.collect do |f|
      if f[:name].eql?('client_display_id') && f[:value].present?
        workspace_records = Account.current.workspaces_from_cache.select { |ws| f[:value].include?(ws.display_id.to_s) }
        f[:init_data] = entity_metadata_for_records(workspace_records, { view: :autocomplete }).values
      end
    end
  end

  def add_catalog_item_meta(filter_data)
    data = filter_data[:actions]
    data.each do |obj|
      next unless obj[:name].eql?("generate_document") && obj[:value].present?
      catalog_items = Workspace.current.catalog_items.where(id: obj[:value])
      obj[:value] = catalog_items.map { |item| item.slice(:id, :name, :display_id, :item_type, :configs) }
    end
  end

  def add_document_template_fields(data, node_type)
    return unless node_type == :action
    return unless Account.current.esm_doc_list_view?

    generate_document_actions = Array(data[:actions]).select { |action| action[:name] == 'generate_document' }
    template_fields_cache = {}

    generate_document_actions.each do |action|
      attach_template_fields_to_items(action, template_fields_cache)
    end
  end

  def attach_template_fields_to_items(action, template_fields_cache)
    Array(action[:value]).each do |item|
      next unless item.is_a?(Hash)

      catalog_item = Workspace.current.catalog_items.find_by(id: item[:id])
      item[:has_checklist] = catalog_item&.has_checklist

      template_id = catalog_item&.template_id
      next unless template_id

      template_fields_cache[template_id] ||= fetch_document_template_fields(template_id)
      item[:fields] = template_fields_cache[template_id] if template_fields_cache[template_id]
    end
  end

  def fetch_document_template_fields(template_id)
    template = ::DocumentTemplate.find_by(id: template_id)
    return unless template&.form

    fields_data = DocumentGenerator::DocumentTemplateFieldBlueprint.render_as_hash(
      template.form.fields,
      view: :show,
      root: :fields
    )
    fields_data[:fields]
  end

  def add_asset_names(filter_data)
    data = filter_data[:any] || filter_data[:all]
    return if data.blank?
    data.collect do |f|
      if f[:name] == "associated_asset_ids".freeze || f[:name] == "impacted_service_ids".freeze || associated_asset_loop_block?(f)
        if f[:value].present?
          f[:asset_names] = current_account.config_items.permissible(User.current).active.where(id: f[:value]).select("id, name").collect { |item| [item.id, item.name] }
        else
          f[:asset_names] = []
        end
      end
    end
  end

  def add_lookup_names(filter_data)
    add_application_names(filter_data)
    add_contract_names(filter_data)
  end

  def add_application_names(filter_data)
    data = filter_data[:any] || filter_data[:all]
    return if data.blank?
    data.collect do |f|
      if f[:evaluate_on] == "application".freeze && f[:name] == "software_name".freeze && f[:value].present?
          f[:id_name_mapping] = current_account.cmdb_applications
                                               .where(id: f[:value])
                                               .select("id, name, config_name")
                                               .map { |item| [item.id, item.config_name.present? ? "#{item.name} - #{item.config_name}" : item.name] }.to_h
      end
    end
  end

  def add_contract_names(filter_data)
    data = filter_data[:any] || filter_data[:all]
    return if data.blank?
    data.collect do |f|
      if f[:evaluate_on] == "application_user".freeze && f[:name] == "contract".freeze && f[:value].present?
        f[:id_name_mapping] = current_account.cmdb_contracts
                                             .where(id: f[:value])
                                             .select("id, name")
                                             .map { |item | [item.id.to_s, item.name] }.to_h
      end
    end
  end

  def multi_timezone_account?
    current_account.features?(:multi_timezone)
  end

  def multi_language_account?
    current_account.features?(:multi_language)
  end

  def department_list
    @department_list ||= fetch_config('department_list')
  end

  def get_event_performer
    [-2, t('admin.observer_rules.event_performer')]
  end

  def ticket_fields_name(field)
    field.prefered_ff_col || field.column_name.presence
  end

  def itil_fields_name field
    field.field_type == Helpdesk::TicketField::DEFAULT_CATEGORY ? field.name : field.column_name
  end

  def ticket_fields_domtype field
    if field.nested_field?
      field.field_type
    elsif field.multi_select_field? || field.non_filterable_field? || field.all_lookup_field?
      field.dom_type
    else
      field.flexifield_def_entry&.flexifield_coltype || field.dom_type
    end
  end

  def itil_fields_domtype field
    (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? "nested_field" : field.dom_type                       
  end

  def ticket_choices field, special_case, nested_special_case
    (field.field_type.to_sym == :nested_field) ? (field.nested_choices_with_special_case(nested_special_case, true)) : special_case + field.translated_choices
  end

  def msf_choices(field)
    module_type.eql?(:ticket) ? field.level1_choices.collect { |c| [c.display_id, c.translated_value] } : field.picklist_values.collect { |c| [c.display_id, c.translated_value] }
  end

  def itil_choices field, special_case, nested_special_case
    Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ? field.nested_choices_with_special_case(nested_special_case, true) : special_case + field.picklist_values.collect { |c| [c.value, c.translated_value] }
  end

  # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def meta_values(filter_hash, node_type = :reader) # meta values passed for reader autocomplete wf configuration
    meta_hsh = {}
    type = filter_hash.keys.first
    value = meta_attr(type, filter_hash)
    custom_object_value = custom_object_meta_attr(type, filter_hash)

    acc = current_account
    meta_hsh[:owner_id] = {}.tap { |hsh| acc.users.where(id: value['owner_id'], helpdesk_agent: 1).each { |usr| hsh[usr.id] = CGI.escapeHTML(usr.name) } } if value['owner_id'].present?
    meta_hsh[:requester_id] = {}.tap { |hsh| acc.users.where(id: value['requester_id']).each { |usr| hsh[usr.id] = CGI.escapeHTML(usr.name) } } if value['requester_id'].present?
    meta_hsh[:department_id] = acc.departments.where(id: value['department_id']).pluck(:id, :name).to_h if value['department_id'].present?
    meta_hsh[:asset] = acc.config_items.where(id: value['asset']).pluck(:id, :name).to_h if value['asset'].present?
    meta_hsh[:requested_catalog_items] = acc.catalog_items.where(id: value['requested_catalog_items']).pluck(:id, :name).to_h if value['requested_catalog_items'].present?
    meta_hsh[:group_id] = {}.tap { |hsh| Workspace.bound_identifier.groups_from_cache.each { |grp| hsh[grp.id] = grp.name if grp.id.in?(value['group_id']) } } if value['group_id'].present?
    meta_hsh[:locations] = acc.cmdb_locations.where(id: value['locations']).pluck(:id, :name).to_h if value['locations'].present?
    meta_hsh[:cabs] = acc.cabs.where(id: value['cabs']).pluck(:id, :name).to_h if value['cabs'].present?
    meta_hsh[:cab] = acc.cabs.where(id: value['cab']).pluck(:id, :name).to_h if value['cab'].present?
    add_itam_meta_values(meta_hsh, value)if Account.current.itam_powered_from_device42?
    meta_hsh[:custom_object] = fetch_choices_for_multiple_custom_objects(custom_object_value) if custom_object_value.present?

    if node_type.eql?(:reader)
      field_name_to_bo_id = {}
      is_custom_object_lookup_reference = filter_hash[type].any? { |filter_element| custom_object_lookup?(filter_element) }
      custom_objects_record_value = fetch_custom_objects_record_values(type, filter_hash, field_name_to_bo_id) if is_custom_object_lookup_reference
      meta_hsh[:custom_objects_meta] = fetch_choices_for_multiple_custom_objects(custom_objects_record_value) if custom_objects_record_value.present?
      add_meta_data_to_filter_hash(filter_hash, type, meta_hsh)
      add_meta_data_for_custom_objects(filter_hash, type, meta_hsh, field_name_to_bo_id) if meta_hsh[:custom_objects_meta].present?
      return
    end
    add_meta_data_to_filter_hash_elements(filter_hash, type, meta_hsh)
  end
  # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def add_meta_data_for_custom_objects(filter_hash, type, meta_hsh, field_name_to_bo_id)
    filters = Array(filter_hash[type])
    custom_object_hash = prepare_custom_object_hash(meta_hsh)
    filters.each do |filter|
      add_custom_object_meta(filter, filter_hash, custom_object_hash, field_name_to_bo_id)
    end
  end

  def add_custom_object_meta(filter, filter_hash, custom_object_hash, field_name_to_bo_id)
    return unless custom_object_lookup?(filter)

    field_name = filter[:name].to_s
    bo_id = field_name_to_bo_id[field_name]
    return if bo_id.blank?

    filter_hash[:meta_data][field_name.to_sym] = custom_object_hash[bo_id.to_s] if custom_object_hash[bo_id.to_s].present?
  end

  def prepare_custom_object_hash(meta_hsh)
    (meta_hsh[:custom_objects_meta] ||= {}).with_indifferent_access
  end

  def fetch_custom_objects_record_values(type, filter_hash, field_name_to_bo_id = {})
    lego_entity = load_bo(filter_hash[:evaluate_on])
    return {} unless lego_entity

    populate_relationship_field_map(lego_entity, field_name_to_bo_id)
    extract_custom_object_values(type, filter_hash, field_name_to_bo_id)
  end

  def populate_relationship_field_map(lego_entity, field_name_to_bo_id)
    lego_entity.fields.each do |field|
      bo_id = field.respond_to?(:field_options) ? field.field_options&.dig("custom_object_id") : nil

      next if bo_id.blank?
      field_name_to_bo_id[field.name.to_s] = bo_id
    end
  end

  def extract_custom_object_values(type, filter_hash, field_name_to_bo_id)
    filter_hash[type].each_with_object({}) do |filter_element, co_values|
      next unless custom_object_lookup?(filter_element)
      filter_element_name = filter_element[:name].to_s
      bo_id = field_name_to_bo_id[filter_element_name]
      next if bo_id.blank?

      co_values[bo_id.to_s] ||= []
      co_values[bo_id.to_s].concat(
        transformed_lookup_ids(filter_element[:value])
      )
    end
  end

  def custom_object_lookup?(filter_element)
    lookup_type = filter_element[:lookup_type]
    return false if lookup_type.blank?

    lookup_type == 'custom_objects'
  end

  def add_meta_data_to_filter_hash(filter_hash, type, meta_hsh)
      filter_hash[:meta_data] = filter_hash[type].each_with_object({}) do |filter_hash_element, output|
        lookup_type = filter_hash_element[:lookup_type]
        if lookup_type.present?
          lookup_type_sym = lookup_type.to_sym
          output[filter_hash_element[:name]] = meta_hsh[lookup_type_sym] if meta_hsh[lookup_type_sym].present?
        end
      end
  end

  def add_meta_data_to_filter_hash_elements(filter_hash, type, meta_hsh)
    filter_hash[type].each do |filter_hash_element|
      lookup_type = filter_hash_element[:lookup_type]
      next if lookup_type.blank?
      lookup_type_sym = lookup_type.to_sym
      if filter_hash_element[:bo_id].present?
        filter_hash_element[:meta_data] =
          meta_hsh.dig(lookup_type_sym, filter_hash_element[:bo_id]) if meta_hsh.dig(lookup_type_sym, filter_hash_element[:bo_id]).present?
      else
        filter_hash_element[:meta_data] = meta_hsh[lookup_type_sym] if meta_hsh[lookup_type_sym].present?
      end
    end
  end

  def meta_attr(type, filter_hash)
    attr_values = {}
    META_ATTR.each do |val|
      attr_values[val] = []
      attr_values.tap do |hsh|
        filter_hash[type].each do |obj|
          hsh[val].concat(transformed_lookup_ids(obj[:value])) if obj[:lookup_type].eql?(val)
        end
      end
    end
    attr_values
  end

  def custom_object_meta_attr(type, filter_hash)
    filter_hash[type].each_with_object({}) do |filter_hash_element, co_values|
      next unless filter_hash_element[:lookup_type].eql?('custom_object')
      bo_id = filter_hash_element[:bo_id]
      co_values[bo_id.to_s] ||= []
      co_values[bo_id.to_s].concat(
        transformed_lookup_ids(filter_hash_element[:value])
      )
    end
  end

  def transformed_lookup_ids(value)
    value.is_a?(Array) ? value.map(&:to_i) : [value.to_i]
  end

  def fetch_choices_for_multiple_custom_objects(bo_id_to_record_ids)
    bo_id_to_record_ids.each_with_object({}) do |(bo_id, record_ids), all_co_choices|
      entity = load_bo(bo_id.to_i)
      all_co_choices[bo_id] = entity ? fetch_choices_for_custom_object(entity, record_ids) : []
    end
  end

  def fetch_choices_for_custom_object(entity, record_ids)
    id_field = entity.form_options['fs_identity_fields'].to_s
    records = fetch_multiple_lego_records(entity.id, record_ids)
    return [] unless records
    records.data.each_with_object({}) do |record, co_choices|
      co_choices[record.data[:bo_display_id]] = record.data[id_field.to_sym]
    end
  end

  def sr_meta_values(filter_hash)
    type = filter_hash.keys.first
    meta_hsh = {}
    acc = current_account
    sr_filters = filter_hash[type].select { |field| field[:parent_value] == 'service_request_fields' && (field[:item_id] && field[:field_id]) }
    sr_filters.each do |filter|
      item = acc.catalog_items.find_by(id: filter[:item_id])
      if item.present?
        meta_hsh.tap { |hsh| item.fields.each { |field| sr_field_name(field, filter[:field_id], hsh) } }
      else
        filter[:item_id] = ''
      end
    end
    filter_hash[:sr_meta_data] = meta_hsh
  end

  def sr_field_name(field, field_id, hsh)
    if field.id == field_id
      hsh[field.name] = field.label
    elsif field.sec_fields
      field.sec_fields.each { |sec_field| hsh[sec_field.name] = sec_field.label if sec_field.id == field_id }
    end
    hsh
  end

  def field_label(field_name)
    Itil::ChangeField.change_fields_custom_labels[field_name.to_sym]
  end

  def meta_data_lookup_fields(filter_data, module_type)
    return if filter_data[:exp] || filter_data[:schedule_data]
    filter_data = filter_data[:actions] || filter_data[:events] || filter_data[:any] || filter_data[:all]
    filter_data.collect do |wf_filter|
      handle_lookup_fields(wf_filter, module_type) if Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(wf_filter[:field_type])
    end
  end

  def meta_data_lookup_fields_ws(workspace, filter_data, module_type)
    return if filter_data[:exp] || filter_data[:schedule_data]
    filter_data = filter_data[:actions] || filter_data[:events] || filter_data[:any] || filter_data[:all]
    filter_data.collect do |wf_filter|
      handle_lookup_fields_ws(workspace, wf_filter, module_type) if Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(wf_filter[:field_type])
    end
  end

  def handle_lookup_fields(wf_filter, module_type)
    module_type = get_filtered_module_type(wf_filter, module_type)
    field_name = (module_type == :asset) ? 'ci_type' : module_type
    ctx = (module_type == :asset) ? current_account : Workspace.current
    field_name_attr, column_name = multi_filter_name(wf_filter)
    column_name ||= ((module_type == :asset) ? :name : :prefered_ff_col)
    lf_field = ctx.safe_send("#{field_name}_fields_from_cache").detect { |field| field.safe_send(column_name) == field_name_attr }
    return if lf_field.blank?

    wf_filter[:value] = Array(wf_filter[:value]) if wf_filter[:value].present? && wf_filter[:value].is_a?(String)
    wf_values = wf_filter[:value].presence || [wf_filter[:from], wf_filter[:to]]
    wf_filter[:init_data] = fetch_config('lookup_init_data', lf_field: lf_field, module_name: module_type, wf_values: wf_values, any: any)
  end

  def handle_lookup_fields_ws(workspace, wf_filter, module_type)
    module_type = get_filtered_module_type(wf_filter, module_type)
    lf_field = workspace.safe_send("#{module_type}_fields_from_cache").detect { |field| field.prefered_ff_col == multi_filter_name(wf_filter) }
    resolved_lookup_values(wf_filter, lf_field, module_type) if lf_field.present?
  end

  def get_filtered_module_type(wf_filter, module_type)
    module_type = get_mod_type_for_task(wf_filter) if module_type == :task
    module_type = @item.data[:target].gsub('parent_', '') if module_type == :task && @item.data[:target] && @item.data[:target].include?('parent_')
    module_type
  end

  def get_mod_type_for_task(wf_filter)
    if @item.data[:target] && @item.data[:target].include?('parent_')
      @item.data[:target].gsub('parent_', '')
    elsif wf_filter[:evaluate_on]
      wf_filter[:evaluate_on]
    end
  end

  def lookup_choices(data_sources = [], single_user_lookup = false)
    [I18n.t("admin.workflow.placeholders.#{module_type}_fields"), I18n.t("admin.workflow.placeholders.#{module_type}_fields"), 'multilevel', actionable_lookup_fields(data_sources, single_user_lookup), "#{module_type}_fields"]
  end

  def add_watcher_choices
    agents_hash = agents.clone
    module_type.eql?(:ticket) ? agents_hash.unshift(lookup_choices([DATA_SOURCES_BY_TOKEN[:agents]])) : agents_hash
  end

  def responder_id_choices
    agents_hash = workspace_agents.clone
    %i(ticket change).include?(module_type) ? agents_hash.unshift(lookup_choices([DATA_SOURCES_BY_TOKEN[:agents]], true)) : agents_hash
  end

  def actionable_lookup_fields(data_sources = [], single_user_lookup = false)
    datasources = data_sources.presence || USER_LOOKUP_DATASOURCES
    lf_field_from_cache = single_user_lookup ? Workspace.current.safe_send("memoized_#{module_type}_lookup_fields").values : Workspace.current.safe_send("#{module_type}_fields_from_cache")
    lf_field_from_cache.collect { |field| { id: field.name, name: field.name, value: RailsFullSanitizer.sanitize(field.label), visible: true, type: 'multilevel', parentID: 'lookup_data' } if datasources.include?(field.data_source) }.compact
  end

  def actionable_lookup_details(filter_data)
    tmp = %w(add_note set_requester set_request_for send_approval_mail add_watcher share_ticket_with add_a_cc)
    filter_data[:actions].each do |data|
      if tmp.include?(data[:name]) && data[:lookup_data].present?
        data[:lookup_data] = meta_lookup_actions(data[:lookup_data])
      elsif data[:name] == 'send_email_to'
        Workflow::BaseSendEmailTransformer.email_options.each do |email_type|
          next unless data[email_type].is_a?(Hash) && data.dig(email_type, 'lookup_data').present?
          data[email_type]['lookup_data'] = meta_lookup_actions(data.dig(email_type, 'lookup_data'))
        end
      elsif (data[:name] == 'responder_id' || data[:name] == 'owner_id') && data[:lookup_data].present?
        data[:lookup_data] = meta_lookup_actions([data[:lookup_data]])
      end
    end
  end

  def meta_lookup_actions(wf_act_name)
    mod_type = @item.data[:target].include?('parent_') ? @item.data[:target].gsub('parent_', '') : module_type
    @ticket_fields_from_cache ||= Workspace.current.safe_send("#{mod_type}_fields_from_cache")
    @ticket_fields_from_cache.collect { |field| { name: "#{I18n.t("admin.workflow.placeholders.#{mod_type}_fields")}.#{field.label}", value: field.name, text: "#{I18n.t("admin.workflow.placeholders.#{mod_type}_fields")}.#{field.label}", parentID: 'lookup_data', id: field.name } if wf_act_name.present? && wf_act_name.include?(field.name) }.compact
  end

  def multi_filter_name(wf_filter)
    if append_or_remove?(wf_filter)
      wf_filter[:name].split('___')[1].to_s
    elsif Account.current.er_wf_loop_node?
      get_name_from_subflow_def(wf_filter)
    else
      wf_filter[:name].to_s
    end
  end

  def append_or_remove?(wf_filter)
    wf_filter[:name].split('___')[0].eql?('append') || wf_filter[:name].split('___')[0].eql?('remove')
  end

  def resolved_lookup_values(wf_filter, lf_field, module_name)
    wf_filter[:value] = Array(wf_filter[:value]) if wf_filter[:value].present? && wf_filter[:value].is_a?(String)
    wf_values = wf_filter[:value].presence || [wf_filter[:from], wf_filter[:to]]
    lookup_values = fetch_lookup_values(lf_field, module_name, wf_values)
    populate_filter_init_data(lookup_values, wf_filter, wf_values)
  end

  def populate_filter_init_data(lookup_values, wf_filter, wf_values)
    wf_values.each { |val| lookup_values.push(any) if val == BLANK_VALUE }
    wf_filter[:init_data] = (lookup_values.map { |val| { id: val[0], name: val[1] } } || [])
  end

  def non_business_workspace?
    return false if  Account.current.esm_cloud_type? && Workspace.current.global?
    Workspace.current.it_like_template?
  end

  def non_global_wf_data
    return {} unless Workspace.multi_workspace_mode? && !check_global_workspace?
    {
      event: [:workspace_id, :workspace_changed, :label, [], 0]
    }
  end

  def workspace_choices
    @workspace_choices = Account.current.workspaces_from_cache.where(
      display_id: fetch_workspace_ids).collect { |ws| [ws.display_id, ws.name] }
  end

  def fetch_workspace_ids
    ws_ids = (Account.current.workspaces_from_cache.visible.pluck(:display_id) - User.current.unaccessible_workspace_ids_to_user)
    CommonConstants::ITIL_MODULES.include?(module_type) ? (ws_ids & Workspace.non_business_ws_ids) : ws_ids
  end

  def trigger_webhook_action
    { name: :trigger_webhook, value: t('trigger_webhook'), domtype: :webhook, unique_action: true, type: 0 }
  end

  def populate_esm_action(data)
    return
  end

  def change_reader_query(lego_entity, filters)
    return unless Account.current.co_lookup_field_type?
    enum_field_options, lookup_field_options = {}, {}
    lego_entity.fields.each do |field|
      enum_field_options[field.name] = field.field_options if field.type.eql?(FIELD_TYPES[:dropdown])
      lookup_field_options[field.name] = field.related_entity_id if co_relationship_field?(field)
    end
    filters.each do |f_name, f_value|
      if lookup_field_options.key?(f_name)
        lookup_record = load_record_by_display_id(lookup_field_options[f_name], f_value.to_i)
        filters[f_name] = lookup_record.id if lookup_record.present?
      elsif enum_field_options.key?(f_name)
        filters[f_name] = enum_dropdown_values(enum_field_options[f_name], f_value, 'value')
      end
    end
  end

  def add_set_description_action
    { name: :set_description, value: t('set_description'), domtype: :description, unique_action: true }
  end

  def runtime_scope
    Workspace.current.global_workspace? ? :account : nil
  end

  def fetch_config(key, *args, **kwargs)
    configuration_module_type = fetch_configuration_module_type
    "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::#{configuration_module_type.to_s.camelize}Configuration".constantize.fetch(key, *args, **kwargs)
  rescue Exception => e
    Rails.logger.info "Exception occured while fetching config for #{module_type}, ErrorMessage = #{e.message}, Backtrace = #{e.backtrace.join("\n\t")}"
    raise e
  end

  def fetch_configuration_module_type
    STRATEGY_CONFIG_MODULE_TYPES.include?(module_type.to_s) ? module_type : :base
  rescue
    # returing base as configuration if in case `fetch_config` method caller place doesnot have module type implementation.
    :base
  end

  # Optimized auto-complete field builder
  # @param column_name [Symbol] The column name for the field
  # @param label [String] The display label for the field
  # @param source_type [Symbol] The source type for auto-complete (e.g., :group, :location)
  # @param field_type [Symbol] The type of field structure (:simple, :detailed, :custom_object)
  # @param bo_id [String] Business object ID for custom object fields (optional)
  # @return [Hash] Auto-complete field configuration hash
  def build_auto_complete_field(column_name, name, label, source_type, field_type = :simple, bo_id = nil)
    base_config = build_base_auto_complete_config(column_name, name, label, source_type)
    case field_type
    when :detailed
      build_detailed_auto_complete_config(base_config, source_type)
    when :custom_object
      build_custom_object_auto_complete_config(base_config, source_type, bo_id)
    else
      base_config
    end
  end

  # Builds base auto-complete configuration
  # @param column_name [Symbol] The column name for the field
  # @param label [String] The display label for the field
  # @param source_type [Symbol] The source type for auto-complete
  # @return [Hash] Base auto-complete configuration
  def build_base_auto_complete_config(column_name, name, label, source_type)
    {
      id: column_name.to_s,
      name: name.to_s,
      value: label.to_s,
      source_type: source_type
    }.merge(COMMON_FIELD_CONFIGS[:auto_complete])
  end

  # Builds detailed auto-complete configuration
  # @param base_config [Hash] The base configuration
  # @param source_type [Symbol] The source type
  # @return [Hash] Detailed auto-complete configuration
  def build_detailed_auto_complete_config(base_config, source_type)
    detailed_config = {
      required: true,
      editable: true,
      visible: true,
      deleted: false,
      field_options: {
        field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s,
        source_id: LOOKUP_ID_BY_NAME[source_type].to_s
      },
      filterable: true,
      searchable: true,
      parent_id: nil,
      choices: [],
      meta: {
        source_name: source_type.to_s,
        is_custom: false
      }
    }
    process_field(base_config.merge(detailed_config).with_indifferent_access)
  end

  # Builds custom object auto-complete field with specific field options
  # @param base_config [Hash] The base configuration from build_base_auto_complete_config
  # @param source_type [Symbol] The source type
  # @param bo_id [String] Business object ID for custom object fields
  # @return [Hash] Custom object auto-complete field configuration
  def build_custom_object_auto_complete_config(base_config, source_type, bo_id)
    detailed_config = {
      required: true,
      editable: true,
      visible: true,
      deleted: false,
      field_options: {
        custom_object_id: bo_id.to_s,
        source_id: LOOKUP_ID_BY_NAME[:custom_object].to_s,
        field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s
      },
      filterable: true,
      searchable: true,
      parent_id: nil,
      choices: [],
      meta: {
        source_name: source_type.to_s,
        is_custom: false,
        deleted_field: false
      }
    }
    process_field(base_config.merge(detailed_config).with_indifferent_access)
  end

  def get_name_from_subflow_def(wf_filter)
    if wf_filter[:parent_type]&.to_sym == :loop_block && wf_filter[:name] == 'id'
      loop_data = @workflow.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:for_loop])&.loop_data.symbolize_keys
      [loop_data[:name].to_s, :name]
    else
      wf_filter[:name].to_s
    end
  end
end
