import { A } from '@ember/array';
import { pluralize } from 'ember-inflector';
import { projectConfig, projectTaskConfig } from 'freshservice/constants/common/associations';
import { NEW_FORM_FIELDS_MAP } from 'freshservice/constants/tickets/associations';
import { NEW_RELEASE_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/release';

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

const processProblemsData = (data) => {
	data.problems = data.problems.map((entity) => {
		return {
			...entity,
			status_name_text: entity.status_name,
		};
	});
}

const processReleasesData = (data) => {
	data.releases = data.releases.map((entity) => {
		return {
			...entity,
			status_name_text: entity.status_name,
		};
	});
}

const generateAssociationsPermissions = ({ parentModel, currentUser, currentAccount, projectService }) => {
	const scopeEditChanges = currentUser.hasScopedAbilities(['edit_changes'], parentModel);

	return {
		viewTickets: currentUser.hasAbility('manage_tickets'),
		viewProblems: currentUser.hasAbility('view_problems'),
		viewReleases: currentUser.hasAbility('view_releases'),
		createOrManageRelease: currentUser.hasAbilities(['create_releases', 'manage_releases']),

		scopedEditEntity: scopeEditChanges,

		createProject: projectService.associationPermission.canCreateProject,
		hasProject: projectService.associationPermission.canAssociateProject,
		deleteProject: projectService.associationPermission.canRemoveAssocations && scopeEditChanges
	};
}

const generateAssociationsConfig = ({ intl, parentModel, permissions,  moment , currentAccount , projectService}) => {
	let baseConfig = {
		moduleName: 'change',
		parentModel,
		entityUrl(entity, subModuleName) {
			if(subModuleName === 'ticket') return `/helpdesk/${pluralize(subModuleName)}/${entity.id}`;
			return `/itil/${pluralize(subModuleName)}/${entity.id}`;
		}
	}

	return [
		{
			...baseConfig,
			subModuleName: 'release',
			subModuleType: null,
			testId: 'release-form',
			isLink: false,
			linkConfig: {},
			fieldsMap: NEW_FORM_FIELDS_MAP,
			fieldConfig: NEW_RELEASE_FIELD_CONFIG,
			excludedFields: ['default_requester'],
			subModuleConfig: {
				list: { adapterOptions: { url: `changes/${parentModel.id}/releases?filter=list` } }
			},
			searchConfig: {
				url: `changes/releases/search?q=`
			},
			multiple: false,
			queryParams: { per_page: 50 },
			urlBasePath: '/itil/releases',
			processData: processReleasesData,
			// translations
			modalTitle: intl.t(`fs.common.modules.associations.release_modal_title`),
			label: intl.t('fs.modules.Release'),
			subLabel: intl.t('fs.common.modules.associations.initiating_change'),
			cardTitle: intl.t('fs.modules.Release'),
			newFormLabel: intl.t('fs.common.modules.associations.new_release'),
			existingModuleLabel: intl.t('fs.common.modules.associations.existing_release'),
			// permissions
			canShowInDropdown: permissions.createOrManageRelease || permissions.viewReleases,
			canCreate: permissions.createOrManageRelease,
			canLinkExisting: true,
			showCardDetailInfo: true,
			showCardLink: permissions.viewReleases,
			showDeleteBtn: permissions.scopedEditEntity,
			renderAsCard: true,
			canLinkSubModuleToModel: true
		},
		{
			...baseConfig,
			subModuleName: 'ticket',
			subModuleType: null,
			testId: 'ticket-form',
			isLink: false,
			linkConfig: null,
			associateConfig: {
				url: `changes/${parentModel.id}/tickets/associate`,
				key: 'item_ids',
				module_type: 'ticket',
				value: 'id'
			},
			dissociateConfig: {
				method: 'DELETE',
				url: (subModel) => {
					return `changes/${parentModel.id}/tickets/${subModel.id}?module_type=ticket`;
				}
			},
			searchConfig: {
				url: `changes/tickets/search?module_type=change&q=`
			},
			isEntityClosed: (model) => (model.status === 5),
			queryParams: { per_page: 50 },
			multiple: true,
			urlBasePath: '/a/tickets',
			processData,
			subModuleConfig: {
				list: { adapterOptions: { url: `changes/${parentModel.id}/tickets?filter=list&module_type=change` } }
			},
			// translations
			modalTitle: intl.t('fs.common.modules.associations.ticket_change_modal_title_associate_entities'),
			label: intl.t('fs.common.modules.associations.tickets_initiating_change'),
			cardTitle: intl.t('fs.common.modules.associations.ticket_initiating_change'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.tickets_initiating_change'),
			existingModuleLabel: null,
			// permissions
			canShowInDropdown: permissions.viewTickets,
			hideSelectAll: false,
			canCreate: false,
			canLinkExisting: true,
			showCardDetailInfo: true,
			showCardLink: permissions.viewTickets,
			showDeleteBtn: permissions.scopedEditEntity,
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
			cardTitle: intl.t('fs.common.modules.associations.ticket_initiating_change_archived'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.tickets_initiating_change_archived'),
			// permissions
			canShowInDropdown: false,
			canCreate: false,
			canLinkExisting: false,
			showCardDetailInfo: true,
			showCardLink: permissions.viewTickets,
			showDeleteBtn: false,
			renderAsCard: currentAccount.hasTempFeature('ticket_archival'),
		},
		{
			...baseConfig,
			subModuleName: 'ticket',
			subModuleType: 'ticket_cause',
			testId: 'ticket-form',
			isLink: false,
			linkConfig: null,
			associateConfig: {
				url: `changes/${parentModel.id}/tickets/associate`,
				key: 'item_ids',
				module_type: 'ticket_cause',
				value: 'id'
			},
			dissociateConfig: {
				method: 'DELETE',
				url: (subModel) => {
					return `changes/${parentModel.id}/tickets/${subModel.id}?module_type=ticket_cause`;
				}
			},
			searchConfig: {
				url: `changes/tickets/search?module_type=change_cause&q=`
			},
			subModuleNameUrl: 'tickets?filter=associated_tickets_caused',
			isEntityClosed: (model) => (model.status === 5),
			queryParams: { per_page: 50 },
			multiple: true,
			urlBasePath: '/a/tickets',
			processData,
			subModuleConfig: {
				list: { adapterOptions: { url: `changes/${parentModel.id}/tickets?filter=list&module_type=change_cause` } }
			},
			hideSelectAll: false,
			// translations
			modalTitle: intl.t('fs.common.modules.associations.incident_change_modal_title_associate_entities'),
			label: intl.t('fs.common.modules.associations.incident_due_to_change'),
			cardTitle: intl.t('fs.common.modules.associations.ticket_caused_change'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.tickets_caused_change'),
			existingModuleLabel: null,
			// permissions
			canShowInDropdown: permissions.viewTickets,
			canCreate: false,
			canLinkExisting: true,
			showCardDetailInfo: true,
			showCardLink: permissions.viewTickets,
			showDeleteBtn: permissions.scopedEditEntity,
			renderAsCard: true,
		},
		{
			...baseConfig,
			subModuleName: 'ticket',
			subModuleType: 'cause_archived',
			testId: 'ticket-form',
			isLink: false,
			linkConfig: {},
			subModuleConfig: null,
			multiple: false,
			urlBasePath: '/a/tickets',
			processData,
			subModuleNameUrl: 'tickets?filter=archived_tickets_caused',
			queryParams: { per_page: 50 },
			// translations
			cardTitle: intl.t('fs.common.modules.associations.ticket_caused_change_archived'),
			cardTitleMultiple: intl.t('fs.common.modules.associations.tickets_caused_change_archived'),
			// permissions
			canShowInDropdown: false,
			canCreate: false,
			canLinkExisting: false,
			showCardDetailInfo: true,
			showCardLink: permissions.viewTickets,
			showDeleteBtn: false,
			renderAsCard: currentAccount.hasTempFeature('ticket_archival'),
		},
		{
			...baseConfig,
			subModuleName: 'problem',
			subModuleType: null,
			subModuleConfig: {
				list: { adapterOptions: { url: `changes/${parentModel.id}/problems?filter=list` } }
			},
			associateConfig: {
				url: `changes/${parentModel.id}/problems/associate`,
				key: 'item_ids',
				module_type: 'problem',
				value: 'id'
			},
			dissociateConfig: {
				method: 'DELETE',
				url: (subModel) => {
					return `changes/${parentModel.id}/problems/${subModel.id}`;
				}
			},
			searchConfig: {
				url: `changes/problems/search?change_id=${parentModel.id}&q=`
			},
			testId: 'problem-form',
			hideSelectAll: false,
			isLink: false,
			linkConfig: null,
			multiple: true,
			showCardDetailInfo: true,
			isEntityClosed: (model) => (model.status === 3),
			queryParams: { per_page: 50 },
			urlBasePath: '/a/problems',
			processData: processProblemsData,
			// translation keys
			cardTitle: intl.t('fs.modules.problem'),
			cardTitleMultiple: intl.t('fs.modules.problems'),
			label: intl.t('fs.common.modules.associations.existing_problem'),
			subLabel: null,
			modalTitle: intl.t(`fs.common.modules.associations.problem_change_modal_title_associate_entities`),
			// permissions
			canShowInDropdown: permissions.viewProblems,
			canCreate: false,
			canLinkExisting: true,
			showCardLink: permissions.viewProblems,
			showDeleteBtn: permissions.scopedEditEntity,
			renderAsCard: true
		},
		{ ...projectConfig({ baseConfig, parentModel, permissions, intl, moment, projectService }) },
		{ ...projectTaskConfig({ baseConfig, parentModel, permissions, intl, moment, projectService }) }
	]
}

const fieldsCopyFromParent = ['priority', 'impact', 'group_id', 'category', 'department_id', 'workspace_id'];

const LINKED_ASSOCIATIONS = {
	ticket: {
		name: 'ticket',
		icon: 'ticket',
		countText: 'fs.common.modules.associations.linked_associations.ticket_count',
		title: 'fs.common.modules.associations.linked_associations.linked_tickets',
		componentName: 'app-components/tcpr-common/linked-associations/tickets',
		countKey: 'associatedIncidentCount'
	},
	problem: {
		name: 'problem',
		icon: 'problems',
		countText: 'fs.common.modules.associations.linked_associations.problem_count',
		title: 'fs.common.modules.associations.linked_associations.linked_problem',
		componentName: 'app-components/tcpr-common/linked-associations/problems',
		countKey: 'associatedProblemCount'
	}
};

export { generateAssociationsConfig, generateAssociationsPermissions, fieldsCopyFromParent, LINKED_ASSOCIATIONS };
