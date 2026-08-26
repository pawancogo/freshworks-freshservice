import Service from '@ember/service';

import { inject as service } from '@ember/service';
import { CHANGE_STATUS_ID_BY_VALUE } from 'freshservice/constants/changes/common';

// TODO - Optimize
export default class PermissionManagerModuleChangeService extends Service {
	@service currentUser;
	@service currentAccount;

	moduleActionPermissions({ model }) {
		return {
			// normal
			canView: this.currentUser.hasAbility('view_changes'),
			canCreate: this.currentUser.hasAbility('create_changes'),
			canEdit: this.currentUser.hasAbility('edit_changes'),
			canMove: this.currentUser.hasAbility('move_changes'),
			canDelete: this.currentUser.hasAbility('delete_changes'),
			// scoped
			scopedView: this.currentUser.hasScopedAbilities(['view_changes'], model),
			scopedCreate: this.currentUser.hasScopedAbilities(['create_changes'], model),
			scopedEdit: this.currentUser.hasScopedAbilities(['edit_changes'], model),
			scopedMove: this.currentUser.hasScopedAbilities(['move_changes'], model),
			scopedDelete: this.currentUser.hasScopedAbilities(['delete_changes'], model)
		}
	}

	canViewTimeEntries(model) {
		const hasTimeTrackingFeature = this.currentAccount.hasTimeTrackingFeature;
		const hasViewScope = this.currentUser.hasScopedAbilities(['view_time_entries'], model);
		const isInvalidEntity = model.deleted; // hide accordion for deleted change

		return hasTimeTrackingFeature && hasViewScope && !isInvalidEntity;
	}

	canEditTimeEntries(model, timeEntryModel) {
		return (
			this.currentUser.hasScopedAbilities(['edit_time_entries'], model) ||
			(this.currentUser.hasScopedAbilities(['view_time_entries'], model) && (timeEntryModel.agentId == this.currentUser.userId))
		);
	}

	closedEntity(model) {
		return model.currentStatus === CHANGE_STATUS_ID_BY_VALUE['CLOSED'];
	}

	getTaskPermissions(model) {
		return {
			manageTasks: this.currentUser.hasScopedAbilities(['manage_change_tasks'], model),
			editDependency: this.currentUser.hasScopedAbilities(['edit_change_tasks_dependency'], model),
			reorder: this.currentUser.hasScopedAbilities(['reorder_change_tasks'], model),
		};
	}

	// page - new | list | details
	computePermissions({ model, page }) {
		// acts as base permissions, which can be used further to compute feature specific permission
		let permissions = this.moduleActionPermissions({ model });
		let taskPermissions = this.getTaskPermissions(model);
		let manageTasks = !this.closedEntity(model) && taskPermissions.manageTasks;

		if(page === 'new') {
			return { ...permissions }
		} else if(page === 'details') {
			return {
				canEdit: permissions.scopedEdit,
				canMove: permissions.scopedMove,
				canDelete: permissions.scopedDelete,
				canView: permissions.canView,
				canCreate: permissions.scopedCreate,
				notes: {
					create: permissions.canCreate,
					edit: permissions.scopedEdit,
					delete: permissions.canDelete,
					attachments: {
						create: permissions.canCreate || permissions.canEdit,
						delete: permissions.canEdit
					}
				},
				assets: {
					create: permissions.scopedEdit,
					edit: permissions.scopedEdit,
					delete: permissions.scopedEdit,
					show: permissions.canView,
				},
				tasks: {
					create: manageTasks,
					edit: manageTasks,
					delete: manageTasks,
					show: permissions.canCreate || permissions.canEdit || permissions.canDelete,
					editDependency: manageTasks && taskPermissions.editDependency,
					reorder: manageTasks && taskPermissions.reorder
				},
				impactedServices: {
					edit: permissions.scopedEdit
				},
				timeEntries: {
					show: this.canViewTimeEntries(model),
					edit: permissions.scopedEdit && this.canEditTimeEntries.bind(this, model),
					disableActions: false
				}
			}
		} else if(page === 'list') {
			return { ...permissions }
		}
	}
}
