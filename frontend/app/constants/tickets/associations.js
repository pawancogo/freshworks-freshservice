import { pluralize } from 'ember-inflector';
import { projectConfig, projectTaskConfig } from 'freshservice/constants/common/associations';
import { JOURNEY_REQUEST_PROP_ACCESSOR_PATHS } from 'freshservice/constants/module-journeys';

import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { NEW_CHANGE_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/change';
import { NEW_PROBLEM_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/problem';
import { MODULE_CONFIG as CHANGE_MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

const NEW_FORM_FIELDS_MAP = {
	default_requester: 'auto-complete',
	default_ticket_type: 'checkbox-group',
	default_workspace: 'power-select-field',
	default_source: 'power-select-field',
  default_change_type: 'power-select-field',
	default_release_type: 'power-select-field',
	default_status: 'power-select-field',
	default_risk: 'power-select-field',
	default_impact: 'power-select-field',
	default_priority: 'power-select-field',
	default_group: 'power-select-field',
	default_agent: 'power-select-field',
	default_department: 'power-select-field',
	default_category: 'power-select-dependent-field',
	custom_dropdown: 'power-select-field',
	custom_multi_select_dropdown: 'multi-select-dropdown-field',
	nested_field: 'power-select-dependent-field',
	default_tags: 'auto-complete',
	default_fr_due_by: 'checkbox-group',
	default_date: 'date-field',
	default_planned_start_date: 'date-time-field',
	default_planned_end_date: 'date-time-field',
	default_planned_effort: 'text-field',
	default_description: 'textarea-field',
	default_subject: 'text-field',
	default_due_by: 'date-time-field',
	default_change_window: 'power-select-field',

	custom_text: 'text-field',
	custom_paragraph: 'textarea-field',
	custom_checkbox: 'checkbox-field',
	custom_date: 'date-time-field',
	custom_number: 'text-field',
	custom_decimal: 'text-field',
	custom_content: 'static-rich-text-field',
	custom_lookup: 'auto-complete',
	custom_multi_lookup: 'auto-complete'
};

const FIELD_NAME_ALIAS = {
	group: 'group_id',
	agent: 'agent_id',
	owner_id: 'agent_id',
	requester: 'requester_id',
	department: 'department_id',
	change_window: 'change_window_id'
}

const RENDER_TYPES = {
	sideModal: 'side-modal'
};

const FORM_DEFAULT_SELECTED_OPTIONS = {
	changeType: 1,
	status: 1,
	impact: 1,
	risk: 1,
	priority: 1,
	releaseType: 1
};

const STATUSES = [
	{ id: 1, value: 'Open' },
	{ id: 2, value: 'Change Requested' },
	{ id: 3, value: 'Closed' }
]

const PRIORITY = [
	{id: 1, value: 'Low'},
	{id: 2, value: 'Medium'},
	{id: 3, value: 'High'},
	{id: 4, value: 'Urgent'}
]

const SHOW_TEMPLATE = {
	problem: false,
	change: true,
	ticket: false
}

const MODULE_CONFIG = {
	'ticket': {
		module: 'ticket',
		moduleCapitalized: 'fs.modules.ticket'
	},
	'problem': {
		module: 'problem',
		moduleCapitalized: 'fs.modules.problem'
	},
	'change': {
		module: 'change',
		moduleCapitalized: 'fs.modules.change'
	},
	'purchase_order': {
		module: 'purchase-order',
		moduleCapitalized: 'fs.associations.purchase_order'
	}
};

const processProblemsData = (data) => {
	data.problems = data.problems.map((entity) => {
		return {
			...entity,
			status_name_text: entity.status_name,
		};
	});
}

const processChangesData = (data) => {
	data.changes = data.changes.map((entity) => {
		return {
			...entity,
			status_name_text: entity.status_name,
		};
	});
}

const generateAssociationsPermissions = ({ parentModel, currentUser, currentAccount, projectService }) => {
	const SR_TYPES = [
		'Service Request',
		'Case',
		'Query',
		'Issue',
		'Request'
	];

	let hasSR = SR_TYPES.includes(parentModel.type);
	let hasItilModules = currentAccount.hasFeature('itil_modules');

	let viewProblems = currentUser.hasAbilities(['view_problems']);
	let createOrManageProblems = currentUser.hasAbilities(['create_problems', 'manage_problems']);

	let viewChanges = currentUser.hasAbilities(['view_changes']);
	let createOrManageChanges = currentUser.hasAbilities(['create_changes', 'manage_changes']);

	let businessAgentRestriction = !parentModel.workspace?.businessWorkspace;

	return {
		businessAgentRestriction,
		// itil
		hasAItilModule: hasItilModules && ((!hasSR && (viewProblems || createOrManageProblems)) || (viewChanges || createOrManageChanges)),
		hasItilModules,
		// ticket
		hasSR,
		removeEntity: !parentModel.archived && currentUser.hasScopedAbilities(['edit_ticket_properties'], parentModel),
		// change
		viewChanges,
		createOrManageChanges,
		scopedViewChange: currentUser.hasScopedAbilities(['view_changes'], parentModel),
		// problem
		viewProblems,
		createOrManageProblems,
		scopedViewProblem: currentUser.hasScopedAbilities(['view_problems'], parentModel),
		// project
		hasProject: projectService.associationPermission.canAssociateProject,
		createProject: projectService.associationPermission.canCreateProject,
		deleteProject: projectService.associationPermission.canRemoveAssocations && !parentModel.archived,
		// PO
		hasPO: hasSR && currentUser.hasAbilities(['create_and_edit_purchase_orders']),
		viewPO: currentUser.hasAbilities(['view_purchase_orders'])
	};
}

const generateAssociationsConfig = ({ intl, parentModel, permissions, moment, currentAccount, projectService }) => {
	// Fields that will be copied from parent ticket (on clicking "Capture details from parent ticket" checkbox) during a
	// new problem or new change creation association flow
	const fieldsCopyFromParent = ['group_id', 'department_id', 'category', 'priority', 'impact', 'workspace_id'];
	let moduleWithRestriction = permissions.hasItilModules && permissions.businessAgentRestriction;
	let baseConfig = {
		moduleName: 'ticket',
		parentModel,
		entityUrl(entity, subModuleName) {
			if(subModuleName === 'purchase_order') {
				return `/a/purchase_orders/${entity.id}`;
			}
			return `/itil/${pluralize(subModuleName)}/${entity.id}`;
		}
	}

	let workspaceConfig = {};
	if(currentAccount.isMultiWorkspaceMode) {
		workspaceConfig['workspace_id'] = GLOBAL_WORKSPACE_DISPLAY_ID;
	}
	let associationConfig = [
		{
			...baseConfig,
			subModuleName: 'journey_request',
			subModuleType: null,
			subModuleNameUrl: 'journey-requests',
			multiple: false,
			showCardDetailInfo: true,
			cardTitle: intl.t('fs.modules.journey-request'),
			cardTitleMultiple: intl.t('fs.modules.journey-request'),
			urlBasePath: '/a/journeys/requests',
			propAccessorPaths: JOURNEY_REQUEST_PROP_ACCESSOR_PATHS,
			canShowInDropdown: false,
			showCardLink: true,
			showDeleteBtn: false,
			renderAsCard: currentAccount.journeysEnabled,
			cardSectionClass: 'journey-request-section',
			hasModule: true
		},
		{
			...baseConfig,
			subModuleName: 'purchase_order',
			subModuleType: null,
			subModuleConfig: {
				list: { adapterOptions: { url: `tickets/${parentModel.id}/unassociated-pos` } }
			},
			testId: 'po-exisitng-list',
			isLink: false,
			linkConfig: null,
			associateConfig: {
				url: `ticket/${parentModel.id}/purchase_orders`,
				key: 'purchase_order_ids',
				value: 'id',
				method: 'POST'
			},
			dissociateConfig: {
				method: 'DELETE',
				url: (subModel) => {
					return `ticket/${parentModel.id}/purchase_orders?purchase_order_ids=${subModel.id}`;
				}
			},
			searchConfig: {
				url: 'purchase_orders/search_po?v='
			},
			subModuleNameUrl: 'purchase-orders',
			multiple: true,
			cardTitle: intl.t('fs.modules.Purchase_order'),
			cardTitleMultiple: intl.t('fs.modules.Purchase_orders'),
			queryParams: { per_page: 10 },
			urlBasePath: '/a/purchase_orders',
			// translation keys
			label: intl.t('fs.common.modules.associations.existing_po'),
			subLabel: null,
			modalTitle: intl.t('fs.common.modules.associations.purchase_order_modal_title'),
			newFormLabel: null,
			existingModuleLabel: null,
			// permissions
			canShowInDropdown: permissions.hasPO,
			canCreate: false,
			canLinkExisting: true,
			showCardLink: permissions.viewPO,
			showDeleteBtn: permissions.removeEntity && permissions.hasPO,
			renderAsCard: permissions.hasSR,
			hasModule: !currentAccount.isEsmCloudType
		},
		{
			...baseConfig,
			subModuleName: 'purchase_order', 
			subModuleType: null,
			subModuleConfig: null,
			testId: 'po-new-form', 
			isLink: true,
			linkConfig: {
				route: 'purchase_orders.new',
				query: { ticketId: parentModel.id, ticketDisplayId: parentModel.displayId }
			},
			associateConfig: null,
			multiple: false,
			urlBasePath: '/a/purchase_order',
			// translation keys
			label: intl.t('fs.common.modules.associations.new_po'),
			modalTitle: null,
			newFormLabel: null,
			existingModuleLabel: null,
			subLabel: null,
			// permissions
			canShowInDropdown: permissions.hasPO,
			canCreate: false,
			canLinkExisting: false,
			showCardLink: null,
			showDeleteBtn: null,
			renderAsCard: false,
			hasModule: !currentAccount.isEsmCloudType
		},
		{ 
			...baseConfig,
			subModuleName: 'problem', 
			subModuleType: null,
			subModuleConfig: {
				list: { adapterOptions: { url: `tickets/${parentModel.id}/problems?filter=list` } }
			},
			testId: 'problem-form', 
			isLink: false,
			linkConfig: null,
			fieldsMap: NEW_FORM_FIELDS_MAP,
			fieldConfig: NEW_PROBLEM_FIELD_CONFIG(moment, currentAccount),
			multiple: false,
			showCardDetailInfo: true,
			isEntityClosed: (model) => (model.status === 3),
			urlBasePath: '/itil/problems',
			eventType: 'problemAssociated', // MKP
			processData: processProblemsData,
			// translation keys
			cardTitle: intl.t('fs.modules.problem'),
			cardTitleMultiple: intl.t('fs.modules.problems'),
			label: intl.t('fs.modules.problem'),
			subLabel: null,
			modalTitle: intl.t(`fs.common.modules.associations.problem_modal_title`),
			newFormLabel: intl.t('fs.common.modules.associations.new_problem'),
			existingModuleLabel: intl.t('fs.common.modules.associations.existing_problem'),
			// permissions
			fieldsCopyFromParent,
			canShowInDropdown: !permissions.hasSR && moduleWithRestriction && (permissions.createOrManageProblems || permissions.viewProblems),
			canCreate: permissions.createOrManageProblems,
			canLinkExisting: true,
			showCardLink: permissions.scopedViewProblem,
			showDeleteBtn: permissions.removeEntity && permissions.scopedViewProblem,
			renderAsCard: !permissions.hasSR,
			hasModule: !currentAccount.isEsmCloudType
		},
		{
			...baseConfig,
			subModuleName: 'change',
			subModuleType: null,
			subModuleConfig: {
				list: { change_type: 'change', ticket_id: parentModel.id, adapterOptions: { url: `tickets/${parentModel.id}/changes?filter=list` } }
			},
			testId: 'change-form',
			isLink: false,
			linkConfig: null,
			dissociateConfig: { body: { change_type: 'change' } },
			createConfig: { body: { change_type: 'change' } },
			eventType: 'changeAssociated', // MKP
			fieldsMap: NEW_FORM_FIELDS_MAP,
			fieldConfig: NEW_CHANGE_FIELD_CONFIG,
			maintenanceWindowHintComponent: CHANGE_MODULE_CONFIG.maintenanceWindowHintComponent,
			queryParams: { change_type: 'change' },
			urlBasePath: '/itil/changes',
			processData: processChangesData,
			// translation keys
			modalTitle: intl.t(`fs.common.modules.associations.change_modal_title`),
			label: intl.t('fs.common.modules.associations.change_initiated_ticket'),
			subLabel: intl.t('fs.common.modules.associations.initiated_ticket'),
			newFormLabel: intl.t('fs.common.modules.associations.new_change'),
			existingModuleLabel: intl.t('fs.common.modules.associations.existing_change'),
			cardTitle: intl.t('fs.common.modules.associations.change_initiated_ticket'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.changes_initiated_ticket'),
			// permissions
			fieldsCopyFromParent,
			associateConfig: { url: `tickets/${parentModel.id}/changes/associate`, key: 'item_ids', value: 'id', method: 'PUT', body: { change_type: 'change', type: 'link' } },
			canShowInDropdown: moduleWithRestriction && (permissions.createOrManageChanges || permissions.viewChanges),
			canCreate: permissions.createOrManageChanges,
			canLinkExisting: true,
			multiple: true,
			showCardLink: permissions.scopedViewChange,
			showDeleteBtn: permissions.removeEntity && permissions.scopedViewChange,
			showCardDetailInfo: true,
			renderAsCard: true,
			confirmationModalConfigs: {
				warningTitle: 'fs.changes.blackout_window_conflict_warning_title',
				warningMessage: 'fs.changes.blackout_window_warning_msg_name'
			},
			additionalNewFormComponent: {
				componentName: 'module-changes/new/planning-fields'
			},
			onTemplateChangeCallbackFn: 'prefillPlanningFieldsToModel',
			onBeforeSaveCallbackFn: 'attachPlanningFieldsToModel',
			onDestroyCallbackFn: 'unloadPlanningFields',
			fetchTemplateQueryParam: { use_limit: false },
			hasModule: !currentAccount.isEsmCloudType
		},
		{ 
			...baseConfig,
			subModuleName: 'change',
			subModuleType: 'change_cause',
			subModuleConfig: {
				list: { change_type: 'change_cause', ticket_id: parentModel.id, adapterOptions: { url: `tickets/${parentModel.id}/changes?filter=list` } }
			},
			createConfig: { body: { change_type: 'change_cause' } },
			eventType: 'changeAssociated', // MKP
			testId: 'change-cause-form',
			isLink: false,
			linkConfig: null,
			dissociateConfig: { body: { change_type: 'change_cause' } },
			queryParams: { change_type: 'change_cause' },
			urlBasePath: '/itil/changes',
			processData: processChangesData,
			// translation keys
			modalTitle: intl.t(`fs.common.modules.associations.change_modal_title`),
			newFormLabel: null,
			label: intl.t('fs.common.modules.associations.change_initiating_ticket'),
			subLabel: intl.t('fs.common.modules.associations.initiating_ticket'),
			existingModuleLabel: intl.t('fs.common.modules.associations.existing_change'),
			cardTitle: intl.t('fs.common.modules.associations.change_initiating_ticket'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.changes_initiating_ticket'),
			// permissions
			associateConfig: { url: `tickets/${parentModel.id}/changes/associate`, key: 'item_ids', value: 'id', method: 'PUT', body: { change_type: 'change_cause', type: 'link' } },
			canShowInDropdown: !permissions.hasSR && moduleWithRestriction && permissions.viewChanges,
			canCreate: false,
			canLinkExisting: true,
			multiple: true,
			showCardLink: permissions.scopedViewChange,
			showDeleteBtn: permissions.removeEntity && permissions.scopedViewChange,
			showCardDetailInfo: true,
			renderAsCard: true,
			confirmationModalConfigs: {
				warningTitle: 'fs.changes.blackout_window_conflict_warning_title',
				warningMessage: 'fs.changes.blackout_window_warning_msg_name'
			},
			hasModule: !currentAccount.isEsmCloudType
		},
		{ ...projectConfig({ baseConfig, parentModel, permissions, intl, moment, projectService }) },
		{ ...projectTaskConfig({ baseConfig, parentModel, permissions, intl, moment, projectService }) }
	]
	return associationConfig.filter(config => config.hasModule);
}

const DEFAULT_CATEGORY = 'default_category';

// const TICKET_EXCLUDED_FIELDS = ['ticket_type'];
const NO_CLEAR_OPTION_FIELDS = [ 'default_source', 'default_status', 'default_urgency', 'default_impact', 'default_priority'];

export { SHOW_TEMPLATE, FIELD_NAME_ALIAS, NEW_FORM_FIELDS_MAP, FORM_DEFAULT_SELECTED_OPTIONS, MODULE_CONFIG, STATUSES, PRIORITY, NO_CLEAR_OPTION_FIELDS, DEFAULT_CATEGORY, RENDER_TYPES, generateAssociationsConfig, generateAssociationsPermissions }
