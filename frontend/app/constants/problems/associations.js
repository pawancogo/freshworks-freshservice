import { A } from '@ember/array';
import { pluralize } from 'ember-inflector';
import { projectConfig, projectTaskConfig } from 'freshservice/constants/common/associations';

import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { NEW_FORM_FIELDS_MAP } from 'freshservice/constants/tickets/associations';
import { NEW_CHANGE_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/change';

const processData = (data) => {
	data.tickets = data.tickets.map((entity) => {
		if(data.requesters && entity.requester_id) {
		  entity.requester = A(data.requesters).findBy('id', entity.requester_id);
		}

		return {
			...entity,
			status_name_text: entity.status_name,
			priority_name_text: entity.priority_name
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

const generateAssociationsPermissions = ({ parentModel, currentUser, projectService }) => {
	let viewChanges = currentUser.hasAbility('view_changes');
	let editProblems = currentUser.hasAbility('edit_problems');
	let createOrManageChange = currentUser.hasAbilities(['create_changes', 'manage_changes']);

	return {
		// tickets
		viewTickets: currentUser.hasAbility('manage_tickets'),
		// change
		viewChanges,
		createOrManageChange,
		// problem
		editProblems,
		scopedEditProblems: currentUser.hasScopedAbilities(['edit_problems'], parentModel),
		// project
		createProject: projectService.associationPermission.canCreateProject,
		hasProject: projectService.associationPermission.canAssociateProject,
		deleteProject: projectService.associationPermission.canRemoveAssocations && editProblems
	}
}

const generateAssociationsConfig = ({ intl, parentModel, permissions, moment, currentAccount, projectService }) => {
	let baseConfig = {
		moduleName: 'problem',
		parentModel,
		entityUrl(entity, subModuleName) {
			if(subModuleName === 'ticket') return `/helpdesk/${pluralize(subModuleName)}/${entity.id}`;
			return `/itil/${pluralize(subModuleName)}/${entity.id}`;
		}
	}

	return [
		{
			...baseConfig,
			subModuleName: 'change',
			subModuleType: null,
			testId: 'change-form',
			isLink: false,
			linkConfig: {},
			fieldsMap: NEW_FORM_FIELDS_MAP,
			fieldConfig: NEW_CHANGE_FIELD_CONFIG,
			maintenanceWindowHintComponent: MODULE_CONFIG.maintenanceWindowHintComponent,
			subModuleConfig: {
				list: { adapterOptions: { url: `problems/${parentModel.id}/changes?filter=list` } }
			},
			associateConfig: {
				url: `problems/${parentModel.id}/changes/associate`,
				key: 'item_ids',
				value: 'id'
			},
			dissociateConfig: {
				method: 'DELETE',
				url: (subModel) => {
					return `problems/${parentModel.id}/changes/${subModel.id}`;
				}
			},
			multiple: true,
			queryParams: { per_page: 50 },
			urlBasePath: '/itil/changes',
			processData: processChangesData,
			// translations
			modalTitle: intl.t(`fs.common.modules.associations.change_modal_title`),
			label: intl.t('fs.common.modules.associations.change_initiated_problem'),
			subLabel: intl.t('fs.common.modules.associations.initiated_problem'),
			cardTitle: intl.t('fs.common.modules.associations.change_initiated_problem'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.changes_initiated_problem'),
			newFormLabel: intl.t('fs.common.modules.associations.new_change'),
			existingModuleLabel: intl.t('fs.common.modules.associations.existing_change'),
			// permissions
			canShowInDropdown: permissions.createOrManageChange || permissions.viewChanges,
			canCreate: permissions.createOrManageChange,
			canLinkExisting: true,
			showCardDetailInfo: true,
			showCardLink: permissions.viewChanges,
			showDeleteBtn: permissions.viewChanges && permissions.scopedEditProblems,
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
			onDestroyCallbackFn: 'unloadPlanningFields'
		},
		{
			...baseConfig,
			subModuleName: 'ticket', 
			subModuleType: null, 
			testId: 'ticket-form',
			isLink: false,
			linkConfig: null,
			associateConfig: {
				url: `problems/${parentModel.id}/tickets/associate`,
				key: 'item_ids',
				value: 'id'
			},
			dissociateConfig: {
				method: 'DELETE',
				url: (subModel) => {
					return `problems/${parentModel.id}/tickets/${subModel.id}`;
				}
			},
			searchConfig: {
				url: `problems/tickets/search?q=`
			},
			isEntityClosed: (model) => (model.status === 5),
			queryParams: { per_page: 50 },
			multiple: true,
			urlBasePath: '/a/tickets',
			processData,
			subModuleConfig: {
				list: { adapterOptions: { url: `problems/${parentModel.id}/tickets?filter=list` } }
			},
			// translations
			modalTitle: intl.t('fs.common.modules.associations.ticket_problem_modal_title_associate_entities'),
			label: intl.t('fs.common.modules.associations.existing_ticket'),
			cardTitle: intl.t('fs.common.modules.associations.existing_ticket'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.existing_tickets'),
			existingModuleLabel: null,
			// permissions
			canShowInDropdown: permissions.viewTickets,
			canCreate: false,
			canLinkExisting: true, // if it is shown in dropdown than this will be truthy
			showCardDetailInfo: true,
			showCardLink: true,
			showDeleteBtn: permissions.scopedEditProblems,
			renderAsCard: true,
		},
		{
			...baseConfig,
			subModuleName: 'ticket',
			subModuleType: 'archived',
			testId: 'ticket-form',
			isLink: false,
			linkConfig: {},
			subModuleConfig: null,
			multiple: false,
			urlBasePath: '/a/tickets',
			processData,
			subModuleNameUrl: 'tickets?filter=archived',
			queryParams: { per_page: 50 },
			// translations
			cardTitle: intl.t('fs.common.modules.associations.archived_ticket'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.archived_tickets'),
			// permissions
			canShowInDropdown: false,
			canCreate: false,
			canLinkExisting: false,
			showCardDetailInfo: true,
			showCardLink: true,
			showDeleteBtn: false,
			renderAsCard: currentAccount.hasTempFeature('ticket_archival'),
		},
		{ ...projectConfig({ baseConfig, parentModel, permissions, intl, moment, projectService }) },
		{ ...projectTaskConfig({ baseConfig, parentModel, permissions, intl, moment, projectService }) }
	]
}

const fieldsCopyFromParent = ['priority', 'impact', 'group_id', 'category', 'department_id', 'workspace_id'];

export { generateAssociationsConfig, generateAssociationsPermissions, fieldsCopyFromParent };
