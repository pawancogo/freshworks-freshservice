# frozen_string_literal: true
module FormService::Constants
	FORM_MODULES = { employee_onboarding: 1, purchase_order: 2, cmdb_application: 3, time_sheet: 4,
		ticket_task: 5, change_task: 6, problem_task: 7, release_task: 8, ticket_archival: 9, offboarding: 10, offboarding_asset: 11,
    offboarding_software: 12, workspace: 13, service_catalog_reference_form: 14, journey_task: 15, global_problem_form: 16, local_workspace_problem_form: 17, entity: 18 }
	IT_TASK_TABLE_PARENT_INFO = { parent_class: 'Itil::ItTask', parent_name: 'it_task', parent_id: 'it_task_id', type: 'json'}

    TASK_FORM_TO_ID_MAP = FORM_MODULES.slice(:ticket_task, :problem_task, :change_task, :release_task, :journey_task)
    OFFBOARDING_FORM_TO_ID_MAP = FORM_MODULES.slice(:offboarding, :offboarding_asset, :offboarding_software)

    ID_TO_TASK_FORM_MAP = TASK_FORM_TO_ID_MAP.invert

    IT_TASK_MODULE_WITH_TASKABLE_TYPES = [
      [5, 'Helpdesk::Ticket'],
      [6, 'Itil::Change'],
      [7, 'Itil::Problem'],
      [8, 'Itil::Release']
    ].freeze

    IT_TASK_MODULE_WITH_TASKABLE_TYPE_HASH = Hash[IT_TASK_MODULE_WITH_TASKABLE_TYPES.map { |i| [i[0], i[1]] }].freeze
    TASK_MODULE_ID_MAPPING = Hash[IT_TASK_MODULE_WITH_TASKABLE_TYPES.map { |i| [i[0], i[1].demodulize.downcase] }].freeze

	KLASS_TABLE_PARENT_INFO = {
    cmdb_application: { parent_class: 'Cmdb::Application', parent_name: 'application', parent_id: 'application_id', type: 'mediumblob', mod_association:'cmdb_applications'},
    time_sheet: { parent_class: 'Helpdesk::TimeSheet', parent_name: 'time_sheet', parent_id: 'time_sheet_id', type: 'json'},
    workspace: { parent_class: 'Client', parent_name: 'workspace', parent_id: 'workspace_id', type: 'json'},
    purchase_order: { parent_class: 'Pom::PurchaseOrder', parent_name: 'purchase_order', parent_id: 'purchase_order_id', type: 'mediumblob'},
    entity: { parent_class: 'Entity::Entity', parent_name: 'entity', parent_id: 'entity_id', type: 'json'},
    ticket_task: IT_TASK_TABLE_PARENT_INFO,
    problem_task: IT_TASK_TABLE_PARENT_INFO,
    change_task: IT_TASK_TABLE_PARENT_INFO,
    release_task: IT_TASK_TABLE_PARENT_INFO
    }

  CUSTOM_RICH_TEXT_FIELD_TYPE = 'custom_rich_text'.freeze
  CUSTOM_ATTACHMENT_FIELD_TYPE = 'custom_attachment'.freeze
end
