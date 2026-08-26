# frozen_string_literal: true
module ActivitiesLog::Transformers::Modules::ConditionNodesTransformer
  include ActivitiesLog::Transformers::Modules::ExpressionNodeTransformer
  # The following ASSOCIATED_ITAM_ENTITIES_LABEL will be looked up only when itam_powered_from_device42 is enabled
  # and any entity is selected in the condition node.
  ASSOCIATED_ITAM_ENTITIES_LABEL = {
    associated_d42_device_ids: 'admin.workflow.placeholders.associated_inventory_devices',
    associated_d42_resource_ids: 'admin.workflow.placeholders.associated_inventory_resources',
    associated_d42_asset_ids: 'admin.workflow.placeholders.associated_inventory_assets',
    associated_d42_business_service_ids: 'admin.workflow.placeholders.associated_business_services'
  }.freeze
  CONSTANT_CHANGES = [:priority, :impact, :urgency, :approval_status, :change_type, :risk, :release_type, :author_type].freeze
  MODULE_MAPPING = {requester: 'Requester fields', ticket: 'Ticket fields', configitem: 'Asset fields', problem: 'Problem fields',
                    change: 'Change fields', release: 'Release fields', ittask: 'Task fields', applicationuser: 'Software User fields', application: 'Software fields', work_item: 'Work Item fields', pull_request: 'Pull Request fields', user: 'User fields' }.freeze
  MULTILEVEL_LABEL_KEYS = [:parser, :webrequest, :expression, :orchestration, :loop_block, :reader].freeze
  # Reader output placeholders in condition LHS (e.g. R1.field, R4.Impact) — mirror subflow multilevel display.
  READER_PLACEHOLDER_LABEL_REGEX = /\AR\d+/i
  ITTASK_LABELS = {title:'itil.task.title', note: 'itil.task.note', subject_or_description: 'itil.task.title_or_note', status: 'ticket.status',
                    owner_id: 'ticket.agent', group_id: 'ticket.group', workspace_id: 'problem_fields.fields.workspace'}.merge(ASSOCIATED_ITAM_ENTITIES_LABEL).freeze
  RELEASE_LABELS = {subject: 'ticket.subject', description: 'description', subject_or_description: 'subject_or_description', all_attachments: 'admin.workflow.attachments',
                     release_type:'admin.observer_rule.release_type', priority: 'ticket.priority', status:'ticket.status', owner_id: 'ticket.agent', group_id: 'ticket.group', workspace_id: 'problem_fields.fields.workspace'}.merge(ASSOCIATED_ITAM_ENTITIES_LABEL).freeze
  CONFIGITEMS_LABELS = {name:'cmdb.items.new.asset_name', description: 'cmdb.items.new.description', asset_tag:'cmdb.items.new.asset_tag', impact:'cmdb.items.new.impact',
                         location_id:'cmdb.items.new.location', agent_id: 'cmdb.items.new.managed_by', group_id:'cmdb.items.new.group', user_id: 'cmdb.items.new.used_by',
                         author_type: 'cmdb.items.new.created_by', ci_type_id:'cmdb.items.new.type_assets', end_of_life: 'ci_type_fields.default_end_of_life', workspace_id: 'problem_fields.fields.workspace', author_id: 'ci_type_fields.default_author_id', last_updated_source: 'ci_type_fields.default_last_updated_source', last_updated_source_id: 'ci_type_fields.default_last_updated_source_id'}.freeze
  CHANGE_LABELS = {subject: 'ticket.subject', description: 'description', subject_or_description: 'subject_or_description', all_attachments: 'admin.workflow.attachments',
                    priority: 'ticket.priority', status: 'ticket.status', impact: 'admin.observer_rule.impact', change_type:'admin.observer_rule.change_type',
                    risk: 'admin.observer_rule.risk', approval_status: 'admin.observer_rule.approval_status_condition', owner_id: 'ticket.agent', group_id: 'ticket.group', workspace_id: 'problem_fields.fields.workspace', impacted_d42_business_service_ids: 'admin.workflow.placeholders.impacted_business_services'}.merge(ASSOCIATED_ITAM_ENTITIES_LABEL).freeze
  APPLICATIONUSER_LABELS = {name: 'cmdb.application_user.name', email: '', usage: 'cmdb.application_user.usage_percentage', dept_ids: 'cmdb.application_user.department',
                            user_staleness_value: 'cmdb.application_user.state', source: 'cmdb.application_user.source', first_used: 'cmdb.application_user.first_used',
                            last_used: 'cmdb.application_user.last_used', allocated_date: 'cmdb.application_user.allocated_date', contract: 'cmdb.application_user.license'}
  APPLICATION_LABELS = {software_name: 'export_data.fields.sam.application.name', category: 'export_data.fields.sam.application.category', status: 'export_data.fields.sam.application.status', type: 'export_data.fields.sam.application.type',
                         users_count: 'export_data.fields.sam.application.user_count', installations_count: 'export_data.fields.sam.application.installation_count', contract_value: 'export_data.fields.sam.application.contract_value', source: 'export_data.fields.sam.application.sources',
                         managed_by: 'export_data.fields.sam.application.managed_by_email', publisher: 'export_data.fields.sam.application.publisher'}
  WORK_ITEM_LABELS = { wk_title: 'project.title', wk_status: 'js_translations.default_field_labels.Status', wk_type: 'js_translations.default_field_labels.Type', wk_project: 'js_translations.freshrelease.project_name' }.freeze
  PULL_REQUEST_LABELS = { pr_source_branch: 'admin.workflow.pull_request.source_branch', pr_destination_branch: 'admin.workflow.pull_request.destination_branch', pr_title: 'project.title', pr_repository: 'admin.workflow.pull_request.repository', pr_status: 'js_translations.default_field_labels.Status', ci_check_status: 'admin.workflow.ci_check.status' }.freeze
  PROBLEM_LABELS = {impact: 'admin.observer_rule.impact', owner_id: 'ticket.agent', group_id: 'ticket.group', subject: 'ticket.subject', description: 'description',
                     subject_or_description: 'subject_or_description', all_attachments: 'admin.workflow.attachments', priority: 'ticket.priority', status: 'ticket.status', workspace_id: 'problem_fields.fields.workspace'}.merge(ASSOCIATED_ITAM_ENTITIES_LABEL).freeze
  TICKET_LABELS = {from_email: 'from_email', to_emails: 'to_email', ticket_cc: 'ticket_cc', subject_or_description: 'subject_or_description', all_attachments: 'admin.workflow.attachments', priority: 'ticket.priority', impact: 'ticket_fields.fields.impact',
                    urgency: 'ticket_fields.fields.urgency', ticket_type: 'ticket.type', status: 'ticket.status', source: 'ticket.source', created_at: 'ticket.created_during.title',
                    group_id: 'ticket.group', responder_id: 'ticket.agent', service_request_cost: 'ticket.service_cost', approval_status: 'ticket.service_approval',
                    requested_catalog_items: 'ticket.requested_items', requested_catalog_categories: 'ticket.service_category', freddy_suggestion: 'admin.workflow.freddy_suggestion',
                    last_interaction: 'last_interaction', wf_reporting_manager: 'user.reporting_manager', tag_names: 'ticket_fields.fields.tags', inbound_count: 'ticket.inbound_count',
                    outbound_count: 'ticket.outbound_count', associated_asset_ids: 'ticket.associated_assets', due_by: 'ticket.due_date',
                    acknowledged: 'ticket.oncall.acknowledgement', acknowledged_by_id: 'ticket.oncall.ack_by',
                  resource: 'ticket.alert_fields.resource', metric_name: 'ticket.alert_fields.metric_name', metric_value: 'ticket.alert_fields.metric_value',
                  node: 'ticket.alert_fields.node', integration_name: 'ticket.alert_fields.integration_name', severity: 'ticket.alert_filds.severity',
                  subject: 'ticket.alert_fields.subject', state: 'ticket.alert_fields.state', alert_tags: 'ticket.alert_fields.tags',
                  description: 'ticket.alert_fields.description', acknowledged_by: 'ticket.alert_fields.acknowledged_by', workspace_id: 'problem_fields.fields.workspace', wf_requester_responded_at: 'ticket.requester_responded_at', wf_agent_responded_at: 'ticket.agent_responded_at', resolution_notes_data: 'dispatch.ticket_resolution_notes',
                   requested_parent_catalog_category: 'catalog.category.service_catalog', requested_parent_catalog_item: 'catalog.item.name', item_category: 'ticket_fields.form_fields.item', category: 'js_translations.default_field_labels.Category', sub_category: 'js_translations.default_field_labels.Sub-Category', associated_journey: 'ticket.associated_journey'}.merge(ASSOCIATED_ITAM_ENTITIES_LABEL).freeze
  REQUESTED_ITEM_DEFAULTS = {cost: 'catalog.item.cost', delivery_time: 'catalog.category.item.estimated_delivery', quantity: 'catalog.service_request.form.quantity', stage: 'portal.tickets.sr.stage' }.freeze
  REQUESTER_LABELS = {email: 'requester_email', name: 'requester_name', job_title: 'requester_title', time_zone: 'requester_time_zone', language: 'requester_language',
                      location: 'automator.requester_location', reporting_manager_id: 'user.reporting_manager', wf_requester_groups: 'user.requester_group', first_name: 'first_name',
                      last_name: 'last_name', phone: 'user.work_phone', mobile: 'user.mobile_phone', department_head: 'user.department_head', change_department_head: 'export_data.agents.fields.change_department_head',
                      time_format: 'export_data.agents.fields.time_format', location_id:'cmdb.items.new.location', department_ids: 'user.department', group_ids: 'ticket.group', role_ids: 'js_translations.role', vip_user: 'itil.requesters.vip_user'}.freeze
  USER_LABELS = REQUESTER_LABELS.clone
  INPUT_DATA = 'Input Data'
  SUBFLOW_MULTILEVEL_LABEL_REGEX = /\AS\d+\..+\z/


  def workflow_condition_create(changes)
    node_initialise(changes, :create)
    process_condition_create
  end

  def process_condition_create
    condition_name = get_condition_title
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:create, :condition)
    match_data = @changes[:match]
    get_condition_changes(:match)
    if @changes.key?(:exp_body)
      tranform_exp_node_changes(@changes[:exp_body], 'exp_body', :create)
      tranform_exp_node_changes(@changes[:output_type], 'output_type', :create)
    else
      transform_condition_changes
    end
    get_condition_changes(:name, condition_name)
    get_next_node_linkage_on_create(:condition)
    @humanized_changes
  end

  def workflow_condition_update(changes)
    node_initialise(changes, :update)
    process_condition_update
  end

  def process_condition_update
    return {} if @changes.blank?
    condition_name = get_condition_title
    @humanized_changes[:sub_contents] ||= []
    match_data = @changes[:match]
    get_condition_changes(:match)
    if @changes.key?(:exp_body)
      tranform_exp_node_changes(@changes[:exp_body], 'exp_body', :create)
      tranform_exp_node_changes(@changes[:output_type], 'output_type', :create)
    else
      transform_condition_changes
    end
    get_condition_changes(:name, condition_name)
    @humanized_changes
  end

  def workflow_condition_destroy(changes)
    node_initialise(changes, :delete)
    get_linkage_info(:delete, :condition)
    @humanized_changes
  end

  def transform_condition_changes
    @changes.sort_by { |key, _value| key[/\d+/].to_i }.each do |changes|
      condition_name = changes[0].to_s.split('_')
      condition_name.delete_at(0)
      changes[0] = condition_name.join('_')
      @humanized_changes[:sub_contents] << get_human_changes(changes[0].to_sym, changes[1])
      get_subcondition_changes(changes[1][:subconditions]) if changes[0].to_sym.eql?(:requested_catalog_items)
    end
  end

  def get_subcondition_changes(subcondition_changes)
    subcondition_changes.each do |type, changes|
      changes.each do |change|
        value = get_human_changes(change[0], change[1])
        @humanized_changes[:sub_contents] << condition_translate('node.sub_condition', {type: type, value: value})
      end
    end
  end

  # rubocop:disable Metrics/AbcSize
  def get_human_changes(key, changes)
    type = changes[:multilevel_key]
    changes[:value] = get_array_transform(changes[:value], key, type)
    changes[:value] = get_aggregation_changes(changes) if changes[:aggregate_condition].present?
    label_changes = get_label_changes(type, changes, key)
    operator = (changes[:operator].is_a?(Array) ? [translated_operator(changes[:operator][0]), translated_operator(changes[:operator][1])] :
                   translated_operator(changes[:operator]))
    if operator.is_a?(Array) && changes[:value].is_a?(Array)
      operator[0] = transform_relative_operator(operator[0], changes[:value][0]) if relative_operator?(changes[:operator][0])
      if relative_operator?(changes[:operator][1])
        operator[1] = transform_relative_operator(operator[1], changes[:value][1])
        changes.delete(:value)
      end
    end
    if operator.is_a?(Array) && operator[1].nil?
      # delete_case
      changes[:value].blank? ? condition_translate('node.delete.without_value', {label: label_changes, operator: operator[0]}) :
          condition_translate('node.delete.with_value', {label: label_changes, operator: operator[0], value: changes[:value][0]})
    elsif operator.is_a?(Array) && changes[:value].nil?
      # only operator present case
      get_translation_changes(nil, operator, label_changes)
    elsif operator.is_a?(Array) && operator[0].blank?
      # create_case
      get_translation_changes(operator[1], changes[:value], label_changes)
    else
      # update_case
      get_translation_changes(operator, changes[:value], label_changes)
    end
  end
  # rubocop:enable Metrics/AbcSize

  def translated_operator(operator)
    return unless operator
    Va::Constants.operator_list[operator.to_sym].downcase
  end

  def transform_relative_operator(operator, value)
    splitted_ops = operator.split("'x'")
    splitted_ops[0] + value + splitted_ops[1]
  end

  def relative_operator?(operator_name)
    Va::Constants::WF_OPERATOR_TYPES[:date][:relative_values].include?(operator_name)
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize
  def get_translation_changes(operator, value, label_changes)
    if operator.is_a?(Array) && value.is_a?(Array)
      old_val = (operator[0].blank? ? value[0] : (value.nil? ? operator[0] : operator[0].concat(' ').concat(value[0])))
      new_val = (operator[1].blank? ? value[1] : (value.nil? ? operator[1] : operator[1].concat(' ').concat(value[1])))
      get_condition_value('without_value', old_val, new_val, label_changes)
    elsif !operator.is_a?(Array) && value.is_a?(Array)
      (operator.nil? ? get_condition_value('without_value', value[0], value[1], label_changes) :
           get_condition_value('with_operator', value[0], value[1], label_changes,  operator))
    elsif operator.is_a?(Array) && !value.is_a?(Array)
      get_condition_value('operator_change', operator[0], operator[1], label_changes, value)
    else
      get_condition_value('with_operator', nil, value, label_changes,  operator)
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize

  def get_condition_changes(condition, name_change = nil)
    change = name_change || @changes[condition]
    return unless change
    key = (condition.eql?(:name) ? :condition_name : condition)
    @humanized_changes[:sub_contents] << get_condition_translate(key, change[0], change[1])
    @changes.delete(condition) unless name_change
  end

  def get_condition_translate(key, old_val, new_val)
    (old_val.blank? ? condition_translate("create.#{key}", {"#{key}": new_val}) :
         condition_translate("update.#{key}", {"old_#{key}": old_val, "new_#{key}": new_val.blank? ? I18n.t('none') : new_val}))
  end

  def get_condition_value(key, old_val, new_val, label, operator = nil)
    if old_val.blank?
      options = {label: label, value: new_val}
      options[:operator] = operator if operator
      condition_translate("node.create.#{key}", options)
    else
      options = {label: label, old_val: old_val, new_val: new_val}
      options[:operator] = operator if operator
      condition_translate("node.update.#{key}", options)
    end
  end

  def get_condition_title
    @humanized_changes[:content] = condition_translate("#{@operation}.condition_title", {condition_title: @properties[:node_name]})
    @changes.delete(:name)
  end

  def get_array_transform(value, condition, type)
    return (value.is_a?(Array) ? transform_values(value, condition, type).join( '", "') : transform_values(value, condition, type)) unless value.is_a?(Hash)
    [(value[:old].is_a?(Array) ? value[:old].map { |val| transform_values(val, condition, type) }.join('", "') : transform_values(value[:old], condition, type)),
     (value[:new].is_a?(Array) ? value[:new].map { |val| transform_values(val, condition, type) }.join('", "') : transform_values(value[:new], condition, type))]
  end

  def transform_values(value, condition, type)
    return if value.nil?
    case condition
    when :time_zone
      Va::Constants::AVAILABLE_TIMEZONES.to_h.stringify_keys![value]
    when :language
      Va::Constants::AVAILABLE_LOCALES.to_h.stringify_keys![value]
    when :freddy_suggestion
      Hash[*freddy_suggestion.map { |i| [i[0], i[1]] }.flatten][value.to_i]
    when :created_at
      Va::Config::CREATED_DURING_NAMES_BY_KEY[value]
    when *CONSTANT_CHANGES
      dropdown_array_checker(condition, value, MODULE_MAPPING.key(type))
    when :ci_check_status
      devops_dropdown_values(condition, value)
    else
      value
    end
  end

  def devops_dropdown_values(condition, condition_value)
    return if condition_value.blank?
    Va::Constants.safe_send(condition).each do |id, choice|
      return choice if id.eql?(condition_value.to_i)
    end
  end

  # https://confluence.freshworks.com/display/FRES/Tech+doc+for+Workflow+condition+audit+logs
  def get_aggregation_changes(changes)
    aggregate_conditions = Va::Constants::WF_AGGREGATE_CONDITIONS[Itil::WorkflowConditionCentralMethods::DEVOPS_MODULE_MAPPING.key(changes[:multilevel_key])]
    if changes[:value].is_a?(Array) && changes[:value][0].present?
      old_aggregate_condition = "#{changes[:value][0]} #{I18n.t('js_translations.filter_component.operators.for')} #{transform_aggregation_value(aggregate_conditions, changes[:aggregate_condition][0])}"
      new_aggregate_condition = "#{changes[:value][1]} #{I18n.t('js_translations.filter_component.operators.for')} #{transform_aggregation_value(aggregate_conditions, changes[:aggregate_condition][1])}" if changes[:aggregate_condition][1].present?
      [old_aggregate_condition, new_aggregate_condition]
    elsif changes[:value].is_a?(Array) && changes[:value][0].blank?
      new_aggregate_condition = "#{changes[:value][1]} #{I18n.t('js_translations.filter_component.operators.for')} #{transform_aggregation_value(aggregate_conditions, changes[:aggregate_condition][1])}"
      [nil, new_aggregate_condition]
    else
      # this condition is executed if only the operator is changed or if only the aggregate condition is changed
      new_aggregate_condition = "#{changes[:value]} #{I18n.t('js_translations.filter_component.operators.for')} #{transform_aggregation_value(aggregate_conditions, changes[:aggregate_condition][1])}"
      return new_aggregate_condition if changes[:aggregate_condition][0].eql?(changes[:aggregate_condition][1])
      ["#{changes[:value]} #{I18n.t('js_translations.filter_component.operators.for')} #{transform_aggregation_value(aggregate_conditions, changes[:aggregate_condition][0])}", new_aggregate_condition]
    end
  end

  def transform_aggregation_value(aggregate_conditions, value)
    return nil if value.blank?
    condition_key = aggregate_conditions.detect { |id, _key| id == value.to_i }
    I18n.t(condition_key[1]) if condition_key.present?
  end

  def condition_translate(key, options = {})
    I18n.t("audit_log.workflow.condition.#{key}", **options)
  end

  def get_label_changes(type, changes, key)
    ml = changes['multilevel_label'] || changes[:multilevel_label]
    return ml if condition_label_use_multilevel_path?(key, ml)

    changes[:field_name] = requested_item_defaults(changes[:field_name].to_sym) if %w[cost delivery_time quantity stage].include?(changes[:field_name])
    return (type.present? ? type.concat('.').concat( changes[:field_name]) : changes[:field_name]) if changes[:field_name]
    value = resolve_condition_audit_label(send("get_#{MODULE_MAPPING.key(type)}_labels", key))
    (type.present? ? type.concat('.').concat(value) : value)
  end

  # Unresolved / deleted field: blank label, I18n.t(nil) "Translation missing:", or ticket unknown key (via get_ticket_labels).
  def resolve_condition_audit_label(label)
    str = label.to_s
    return I18n.t('audit_log.workflow.condition.deleted_field_label', default: 'Deleted field') if str.blank? || str.start_with?('Translation missing:')

    label
  end

  def condition_label_use_multilevel_path?(key, multilevel_label)
    MULTILEVEL_LABEL_KEYS.include?(key) ||
      condition_label_reader_multilevel_path?(multilevel_label) ||
      condition_label_subflow_multilevel_path?(multilevel_label)
  end
  private :condition_label_use_multilevel_path?

  def condition_label_reader_multilevel_path?(multilevel_label)
    Account.current.er_wf_reader_audit_log? &&
      multilevel_label.present? &&
      multilevel_label.match?(READER_PLACEHOLDER_LABEL_REGEX)
  end
  private :condition_label_reader_multilevel_path?

  def condition_label_subflow_multilevel_path?(multilevel_label)
    Account.current.er_subflow_list? &&
      multilevel_label.present? &&
      (multilevel_label.include?(INPUT_DATA) || multilevel_label.match?(SUBFLOW_MULTILEVEL_LABEL_REGEX))
  end
  private :condition_label_subflow_multilevel_path?

  # These labels are taken from lib/va/wf_automation_definition.rb -> add_contact_filters
  # Make sure both methods are in sync
  def get_requester_labels(value)
    condition_label = ((value == :department_names) ? (Account.current.msp_enabled? ? 'company_name' : 'department_name') : REQUESTER_LABELS[value])
    I18n.t(condition_label)
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> add_contact_filters('user')
  # Make sure both methods are in sync
  def get_user_labels(value)
    condition_label = ((value == :department_names) ? (Account.current.msp_enabled? ? 'company_name' : 'department_name') : USER_LABELS[value])
    I18n.t(condition_label)
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> ticket_filters_def
  # Make sure both methods are in sync
  def get_ticket_labels(value)
    return (Account.current.msp_enabled? ? I18n.t('company_name') : I18n.t('department_name')) if value == :department_id
    return (Account.current.msp_enabled? ? I18n.t('itil.departments.department_head_msp') : I18n.t('itil.departments.department_head')) if value == :wf_department_head
    Helpdesk::TicketField.customised_labels_for_default_fields[value] || (TICKET_LABELS[value].present? ? I18n.t(TICKET_LABELS[value]) : resolve_condition_audit_label(nil))
  end

  def requested_item_defaults(value)
    I18n.t(REQUESTED_ITEM_DEFAULTS[value])
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> problem_filters_def
  # Make sure both methods are in sync
  def get_problem_labels(value)
    condition_label = ((value == :department_id) ? (Account.current.msp_enabled? ? 'department_name_msp' : 'department_name') : PROBLEM_LABELS[value])
    I18n.t(condition_label)
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> change_filters_def
  # Make sure both methods are in sync
  def get_change_labels(value)
    condition_label = ((value == :department_id) ? (Account.current.msp_enabled? ? 'department_name_msp' : 'department_name') : (Itil::ChangeConstants::DEFAULT_EDITABLE_FIELDS.include?(value.to_sym) ? Itil::ChangeField.change_fields_custom_labels[value.to_sym] : CHANGE_LABELS[value]))
    I18n.t(condition_label, default: condition_label)
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> add_work_item_filters
  # Make sure both methods are in sync
  def get_work_item_labels(value)
    I18n.t(WORK_ITEM_LABELS[value])
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> add_pull_request_filters
  # Make sure both methods are in sync
  def get_pull_request_labels(value)
    I18n.t(PULL_REQUEST_LABELS[value])
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> asset_filters_def
  # Make sure both methods are in sync
  def get_configitem_labels(value)
    condition_label = ((value == :department_id) ? (Account.current.msp_enabled? ? 'user.department_msp' : 'user.department') : CONFIGITEMS_LABELS[value])
    I18n.t(condition_label)
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> application_user_filters_def
  # Make sure both methods are in sync
  def get_applicationuser_labels(value)
    condition_label = ((value == :department_id) ? (Account.current.msp_enabled? ? 'user.department_msp' : 'user.department') : APPLICATIONUSER_LABELS[value])
    I18n.t(condition_label)
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> application_user_filters_def
  # Make sure both methods are in sync
  def get_application_labels(value)
    condition_label = ((value == :department_id) ? (Account.current.msp_enabled? ? 'user.department_msp' : 'user.department') : APPLICATION_LABELS[value])
    I18n.t(condition_label)
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> release_filters_def
  # Make sure both methods are in sync
  def get_release_labels(value)
    condition_label = ((value == :department_id) ? (Account.current.msp_enabled? ? 'department_name_msp' : 'department_name') : RELEASE_LABELS[value])
    I18n.t(condition_label)
  end

  # These labels are taken from lib/va/wf_automation_definition.rb -> freddy_suggestion()
  # Make sure both methods are in sync
  def freddy_suggestion
    [[0, I18n.t('admin.workflow.freddy_thank_you')]]
  end

  # These labels are taken from lib/va/task_wf_automation_definition.rb -> task_filters_def()
  # Make sure both methods are in sync
  def get_ittask_labels(value)
    I18n.t(ITTASK_LABELS[value])
  end
end
