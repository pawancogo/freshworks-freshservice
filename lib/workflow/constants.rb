# frozen_string_literal: true
module Workflow::Constants
  TRUE = 1
  FALSE = 0
  APPROVED = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
  REJECTED = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
  NOT_DEFAULT_TEMPLATE = '1'
  FUNCTIONAL_NODE_TYPE = %I(reader)
  NON_BRANCHING_NODES = %I(action reader parser expression subflow loop_block)
  CON_ORC_WEB_NODES = %I(condition orchestration webrequest timer)
  READER_NODE_MOD = %I(ticket problem change release asset task)
  ORC_PARSER_NODE_MOD = %I(ticket problem change release asset task)
  SPECIAL_NODES = %I(reader orchestration parser webrequest expression input subflow loop_block)
  PARSER_DATA_TYPES = %w(string object arrayofobjects arrayofstrings arrayofnumbers number boolean)
  MAX_TIME_DIFF = 24.hours.to_i
  EVENT_BASED_WF_TYPE = 'event'
  SCHEDULED_WF_TYPE = 'schedule'
  SUBFLOW_TYPE = 'subflow'
  LOOP_BLOCK_TYPE = 'loop_block'
  LOOP_BLOCK_NODE_LIMIT = 25
  TIMER_LIMIT = {
    '1': {
      min: 60,
      max: 5184000,
      unit: I18n.t('js_translations.timer_node.seconds'),
      units: I18n.t('js_translations.timer_node.seconds')
    },
    '2': {
      min: 1,
      max: 86400,
      unit: I18n.t('date.minute'),
      units: I18n.t('js_translations.timer_node.minutes')
    },
    '3': {
      min: 1,
      max: 1440,
      unit: I18n.t('date.hour'),
      units: I18n.t('js_translations.timer_node.hours')
    },
    '4': {
      min: 1,
      max: 60,
      unit: I18n.t('date.day'),
      units: I18n.t('js_translations.timer_node.days')
    }
  }
  MAX_TIMER_NODE_PER_WORKFLOW = 5
  MAX_CONDIITONS_PER_READER = 10

  NODE_COUNT_LIMIT_PER_BRANCH = {
    timer: 5
  }

  APPROVAL_JOB_ID_DELIMITER = '*'
  LOOP_APPROVAL_JOB_ID_DELIMITER = '**'

  V2_API_REGEX = %r{.*api\/v2.*}
  V1_DEPRECATED_NODE_LABELS = { trigger_webhook: 'trigger_webhook', webrequest: 'webrequest' }
  FS_DOMAIN_REGEX = /.*\.freshservice\.com.*/
  EVAL_VERSION = "2"
  WORKFLOW_TYPE_SCOPER_MAPPING = {
    EVENT_BASED_WF_TYPE => :all_event_workflows,
    SCHEDULED_WF_TYPE => :all_scheduled_workflows,
    SUBFLOW_TYPE => :all_subflows
  }
  EVENT_NODES_SEQUENCE_NUMBER = Workflow::WORKFLOW_CONSTANTS[:event].to_a
  CONDITION_NODES_SEQUENCE_NUMBER = Workflow::WORKFLOW_CONSTANTS[:condition].to_a
  ACTION_NODES_SEQUENCE_NUMBER = Workflow::WORKFLOW_CONSTANTS[:action].to_a
  SEND_APPROVAL_MAIL_GROUP_LIMIT = 10
  WORKFLOW_RESUMPTION_TYPES = [
    [:everyone, 'everyone',   1],
    [:anyone  , 'anyone'  ,   2],
    [:majority, 'majority',   3],
    [:first_responder, 'first_responder', 4],
    [:approval_status, 'approval_status', 5]
  ]
  WORKFLOW_RESUMPTION_TYPES_BY_KEY = Hash[WORKFLOW_RESUMPTION_TYPES.map { |i| [i[2], i[0]] }]
  WORKFLOW_RESUMPTION_TYPES_BY_TOKEN = Hash[WORKFLOW_RESUMPTION_TYPES.map { |i| [i[0], i[2]] }]
  WORKFLOW_RESUMPTION_TYPES_BY_NAME = Hash[WORKFLOW_RESUMPTION_TYPES.map { |i| [i[2], i[1]] }]
  SORT_ORDER = %w[asc desc ASC DESC].freeze
  NODE_TYPE_LIMITS = {
    subflow:    { limit: Workflow::SUBFLOW_NODE_LIMIT, workflow_type: I18n.t('audit_log.workflow.linkage.subflow') },
    loop_block: { limit: LOOP_BLOCK_NODE_LIMIT, workflow_type: I18n.t('js_translations.workflow_apps.wf_node_label.loop_block') }
  }
end
