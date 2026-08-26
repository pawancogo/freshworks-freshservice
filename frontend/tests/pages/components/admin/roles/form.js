import {
  create,
  isVisible,
  isHidden,
  clickable,
  text,
  fillable,
  hasClass,
  is,
  value,
  collection,
  property
} from 'ember-cli-page-object';

const SELECTORS = {
  ANALYTICS_VIEW_TICKETS: '[data-test-field-name="privileges.analytics_view_tickets"]',
  NAV_FREDDY_AI: '[data-test-id="nav-freddy_ai"]',
  FREDDY_CO_PILOT: '[data-test-field-name="privileges.freddy_co_pilot"]'
}

export default create({
  fillRoleName: fillable('[data-test-field-name="name"] input'),
  roleNameValue: value('[data-test-field-name="name"] input'),
  isRoleNameErrorVisible: hasClass('form-field--has-errors', '[data-test-field-name="name"]'),
  fillDescription: fillable('[data-test-field-name="description"] textarea'),
  descriptionValue: value('[data-test-field-name="description"] textarea'),
  isAlertWarningVisible: isVisible('#alerts [data-test-id=fs-alert-id]'),
  isAssetExportOptionVisible:  isVisible('[data-test-field-name="privileges.export_ci"]'),
  isTicketTabVisible: isVisible('[data-test-id="nav-tickets"]'),
  isTimeEntriesTabVisible: isVisible('[data-test-id="nav-time_entries"]'),
  alertWarningText: text('#alerts [data-test-id=fs-alert-id]'),
  isViewAlertsCheckboxDisabled: is(':disabled', '[data-test-field-name="privileges.view_alerts"] input'),
  dependentPrivilegePrompt: {
    scope: '.dependent-privilege-prompt',
    body: text('[data-test-id="ui-modal-body"]'),
  },
  cancelForm: clickable('[data-test-id="role-form-cancel"]'),
  submitRole: clickable('[data-test-id="role-form-submit"]'),
  assetTab: clickable('[data-test-id="nav-cmdb_assets"] button'),
	selectReportingTab: clickable('[data-test-id="nav-reports"] button'),
  clickTimeEntriesTab: clickable('[data-test-id="nav-time_entries"] button'),
  clickTicketsTab: clickable('[data-test-id="nav-tickets"] button'),

	reportsServicesPrivileges: {
		view: {
			scope: '[data-test-field-name="privileges.analytics_view_services"]'
		},
		edit: {
			scope: '[data-test-field-name="privileges.analytics_edit_services"]'
		},
		manage: {
			scope: '[data-test-field-name="privileges.analytics_manage_services"]'
		}
	},

  SurveyResponseReports: {
    view: {
      scope: '[data-test-field-name="privileges.analytics_view_survey_responses"]'
    },
    edit: {
      scope: '[data-test-field-name="privileges.analytics_edit_survey_responses"]'
    },
    manage: {
      scope: '[data-test-field-name="privileges.analytics_manage_survey_responses"]'
    }
  },

  CsatSurveyPrivileges: {
    isViewSurveysVisible : isVisible('[data-test-field-name="privileges.view_surveys"]'),
    isCreateSurveysVisible : isVisible('[data-test-field-name="privileges.create_surveys"]'),
    isEditSurveysVisible : isVisible('[data-test-field-name="privileges.edit_surveys"]'),
    isDeleteSurveysVisible : isVisible('[data-test-field-name="privileges.delete_surveys"]'),
  },

  FreddyAIAgentPrivileges: {
    isViewFreddyAIVisible : isVisible('[data-test-field-name="privileges.analytics_view_freddy_ai_agent"]'),
    isCreateFreddyAIVisible : isVisible('[data-test-field-name="privileges.analytics_manage_freddy_ai_agent"]'),
    isEditFreddyAIVisible : isVisible('[data-test-field-name="privileges.analytics_edit_freddy_ai_agent"]')
  },

  FreddyCoPilotPrivileges: {
      scope: SELECTORS.FREDDY_CO_PILOT,
      isRolesChecked: property('paramchecked')
  },

  ticketsReportsPrivileges: {
    scope: SELECTORS.ANALYTICS_VIEW_TICKETS,
    isVisible: isVisible(),
    click: clickable('input')
  },

  navFreddyAI: {
    scope: SELECTORS.NAV_FREDDY_AI,
    click: clickable('button'),
    inputCheckbox: {
      scope: 'label input',
      checked: property('checked')
    }
  },

  CsatSurveyTriggers: {
    isViewTriggersVisible : isVisible('[data-test-field-name="privileges.view_triggers"]'),
    isCreateTriggersVisible : isVisible('[data-test-field-name="privileges.create_triggers"]'),
    isEditTriggersVisible : isVisible('[data-test-field-name="privileges.edit_triggers"]'),
    isDeleteTriggersVisible : isVisible('[data-test-field-name="privileges.delete_triggers"]'),
  },

  CsatPrivilegesWithoutFlag: {
    isManageCustomerSatisfactionSurveysVisible : isVisible('[data-test-field-name="privileges.manage_customer_satisfaction_surveys"]'),
    isViewSurveysHidden : isHidden('[data-test-field-name="privileges.view_surveys"]'),
    isCreateSurveysHidden : isHidden('[data-test-field-name="privileges.create_surveys"]'),
    isEditSurveysHidden : isHidden('[data-test-field-name="privileges.edit_surveys"]'),
    isDeleteSurveysHidden : isHidden('[data-test-field-name="privileges.delete_surveys"]'),
    isViewTriggersHidden : isHidden('[data-test-field-name="privileges.view_triggers"]'),
    isCreateTriggersHidden : isHidden('[data-test-field-name="privileges.create_triggers"]'),
    isEditTriggersHidden : isHidden('[data-test-field-name="privileges.edit_triggers"]'),
    isDeleteTriggersHidden : isHidden('[data-test-field-name="privileges.delete_triggers"]'),
  },
  WorkflowPrivileges: {
    isWorkflowVisible : isVisible('[data-test-field-name="privileges.manage_dispatch_rules"]'),
  },
  visiblePrivileges: {
    createSharedFields: isVisible('[data-test-field-name="privileges.create_shared_fields"]'),
    editSharedFields: isVisible('[data-test-field-name="privileges.edit_shared_fields"]'),
    deleteSharedFields: isVisible('[data-test-field-name="privileges.delete_shared_fields"]')
  },
  timeEntriesPrivileges: {
    isTabItemVisible : isVisible('.agent-privileges #time_entries'),
    isViewVisible : isVisible('[data-test-field-name="privileges.view_time_entries"]'),
  },

  levelOnePrivileges: collection('.permission .checkbox-field'),

  AssignmentPoliciesPrivileges: {
    isViewVisible: isVisible('[data-test-field-name="privileges.view_assignment_policies"]'),
    isCreateVisible: isVisible('[data-test-field-name="privileges.create_assignment_policies"]'),
    isEditVisible: isVisible('[data-test-field-name="privileges.edit_assignment_policies"]'),
    isDeleteVisible: isVisible('[data-test-field-name="privileges.delete_assignment_policies"]')
  },

  AssignmentPoliciesPrivilegesWithoutFlag: {
    isViewHidden: isHidden('[data-test-field-name="privileges.view_assignment_policies"]'),
    isCreateHidden: isHidden('[data-test-field-name="privileges.create_assignment_policies"]'),
    isEditHidden: isHidden('[data-test-field-name="privileges.edit_assignment_policies"]'),
    isDeleteHidden: isHidden('[data-test-field-name="privileges.delete_assignment_policies"]')
  },

  AgentManagementPrivileges: {
    isRequestForAbsenceVisible: isVisible('[data-test-field-name="privileges.request_for_absence_for_someone_else"]'),
    isManageAgentLoadVisible: isVisible('[data-test-field-name="privileges.manage_agent_load"]'),
    isManageAgentSkillsVisible: isVisible('[data-test-field-name="privileges.manage_agent_skills"]'),
    isManageAgentWorkscheduleVisible: isVisible('[data-test-field-name="privileges.manage_agent_workschedule"]')
  },

  AgentManagementPrivilegesWithoutFlag: {
    isRequestForAbsenceHidden: isHidden('[data-test-field-name="privileges.request_for_absence_for_someone_else"]'),
    isManageAgentLoadHidden: isHidden('[data-test-field-name="privileges.manage_agent_load"]'),
    isManageAgentSkillsHidden: isHidden('[data-test-field-name="privileges.manage_agent_skills"]'),
    isManageAgentWorkscheduleHidden: isHidden('[data-test-field-name="privileges.manage_agent_workschedule"]')
  },

  TimeOffPrivileges: {
    isViewTimeOffVisible: isVisible('[data-test-field-name="privileges.analytics_view_time_off"]'),
    isEditTimeOffVisible: isVisible('[data-test-field-name="privileges.analytics_edit_time_off"]'),
    isManageTimeOffVisible: isVisible('[data-test-field-name="privileges.analytics_manage_time_off"]')
  },

  TimeOffPrivilegesWithoutFlag: {
    isViewTimeOffHidden: isHidden('[data-test-field-name="privileges.analytics_view_time_off"]'),
    isEditTimeOffHidden: isHidden('[data-test-field-name="privileges.analytics_edit_time_off"]'),
    isManageTimeOffHidden: isHidden('[data-test-field-name="privileges.analytics_manage_time_off"]')
  },
  
  permission: collection('.permission', {
    ticketsReportsPrivileges: {
      scope: SELECTORS.ANALYTICS_VIEW_TICKETS,
      isVisible: isVisible(),
      click: clickable('input')
    },
    hintMessage: {
      scope: '[data-test-id="role-info-message"]',
      isVisible: isVisible()
    }
  }),

  AgentPrivileges: {
    viewAgents: clickable('[data-test-field-name="privileges.view_agents"] label'),
    manageAgents: clickable('[data-test-field-name="privileges.manage_agents"] label')
  }
});
