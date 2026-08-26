const ROLE_TYPE_ID_CLASS_MAP = {
	1: 'admin-role', 2: 'agent-role'
};

const ROLE_TYPE_ID_TEXT_MAP = {
	1: 'admin',
	2: 'agent'
};

const ROLE_TYPE_TEXT_ID_MAP = {
	'admin': 1,
	'agent': 2
};

const DEFAULT_TYPE = 2;

const PLAYGOD_ADMIN_PRIVILEGE_FIELD_NAME = 'admin_radio';

const PLAYGOD_ADMIN_PRIVILEGE = 'admin_tasks';

const _ADMIN_MODULES = [
  { name: 'admin' }
];

const _AGENT_MODULES = [
  { name: 'tickets' },
  { name: 'problems', feature: 'itil_modules' },
  { name: 'changes', feature: 'itil_modules' },
  { name: 'releases', feature: 'itil_modules' },
  { name: 'time_entries', account_attrs: ['msp']},
  { name: 'freddy_ai', account_attrs: ['showFreddyAIRoles', 'freddyCopilotLicenseCount'] },
  { name: 'alerts', feature: 'alert_management' },
  { name: 'oncall_schedule', feature: 'oncall_scheduling'},
  { name: 'cmdb_assets',  account_attrs: ['isAssetManagementEnabled'] },
  { name: 'adm_bsm', flag: 'itam_powered_from_device42', feature: 'hardware_asset_management' },
  { name: 'contracts', feature: 'contract' },
  { name: 'orders', feature: 'purchase_order' },
  { name: 'onboarding_requests', feature: 'employee_onboarding' },
  { name: 'offboarding_requests', feature: 'offboarding' },
  { name: 'employee_journeys', feature: 'journeys' },
  { name: 'projects', feature: 'project' },
  { name: 'frprojects', feature: 'fr_project' },
  { name: 'workload_management', feature: 'workload_management' },
  { name: 'announcements' },
  { name: 'solutions' },
  { name: 'reports' },
  { name: 'checklist', account_attrs: ['checklistEnabled'] }
];

const MODULES = {
	admin: _ADMIN_MODULES,
	agent: _AGENT_MODULES
};

const FR_PROJECTS_PRIVILEGES = [
  "view_projects",
  "work_on_projects",
  "manage_own_projects",
  "manage_all_projects"
];

const FREDDY_AI_COPILOT_PRIVILEGES = [
  "ai_solution_article_generator",
  "ai_writing_assistant",
  "ticket_summary_generator",
  "resolution_notes_generator",
  "reply_suggester",
  "freddy_co_pilot",
  "freddy_testcase_generator",
  "freddy_post_incident_report",
  "survey_assist",
  "initiating_change_suggester"
];

/* Add the privileges which are split up into multiple privileges in the below mapping
   Map the old privilege as the key and the new privileges as the value
   and the flag is used to check if the new privileges should be used or not
   Eg:
     edit_ticket_properties: {
       new_privileges: ['move_tickets'],
       flag: "esm_move_ws_controls_v1"
     }
*/
const PRIVILEGE_SPLIT_UP_MAPPING = {};

/* SPLITTED_PRIVILEGES_MAPPING will look like this (will be used in hasAbility method):
   {
     "move_tickets": {
       "old_privilege": "edit_ticket_properties",
       "flag": "esm_move_ws_controls_v1"
     }
   }
*/ 
const SPLITTED_PRIVILEGES_MAPPING =
  Object.entries(PRIVILEGE_SPLIT_UP_MAPPING).reduce((splittedMapping, [oldPrivilege, details]) => {
    details.new_privileges.forEach(newPrivilege => {
      splittedMapping[newPrivilege] = {
        old_privilege: oldPrivilege,
        flag: details.flag
      };
    });
  return splittedMapping;
}, {});

export {
	ROLE_TYPE_ID_TEXT_MAP,
	ROLE_TYPE_ID_CLASS_MAP,
	ROLE_TYPE_TEXT_ID_MAP,
	DEFAULT_TYPE,
	MODULES,
  SPLITTED_PRIVILEGES_MAPPING,
	PLAYGOD_ADMIN_PRIVILEGE_FIELD_NAME,
	PLAYGOD_ADMIN_PRIVILEGE,
  FR_PROJECTS_PRIVILEGES,
  FREDDY_AI_COPILOT_PRIVILEGES
}
