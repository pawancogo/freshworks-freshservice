import Service from '@ember/service';

import { inject as service } from '@ember/service';
import {RELEASE_STATUS_ID_BY_VALUE} from "freshservice/constants/releases/common";

// TODO - Optimize
export default class PermissionManagerModuleReleaseService extends Service {
	@service currentUser;
	@service currentAccount;

	moduleActionPermissions({ model }) {
		return {
			// normal
			canView: this.currentUser.hasAbility('view_releases'),
			canCreate: this.currentUser.hasAbility('create_releases'),
			canEdit: this.currentUser.hasAbility('edit_releases'),
			canMove: this.currentUser.hasAbility('move_releases'),
			canDelete: this.currentUser.hasAbility('delete_releases'),
			// scoped
			scopedView: this.currentUser.hasScopedAbilities(['view_releases'], model),
			scopedCreate: this.currentUser.hasScopedAbilities(['create_releases'], model),
			scopedEdit: this.currentUser.hasScopedAbilities(['edit_releases'], model),
			scopedMove: this.currentUser.hasScopedAbilities(['move_releases'], model),
			scopedDelete: this.currentUser.hasScopedAbilities(['delete_releases'], model)
		}
	}

	canViewTimeEntries(model) {
		const hasTimeTrackingFeature = this.currentAccount.hasTimeTrackingFeature;
		const hasViewScope = this.currentUser.hasScopedAbilities(['view_time_entries'], model);
		const isInvalidEntity = model.deleted; // hide accordion for deleted release

		return hasTimeTrackingFeature && hasViewScope && !isInvalidEntity;
	}

	canEditTimeEntries(model, timeEntryModel) {
		return (
			this.currentUser.hasScopedAbilities(['edit_time_entries'], model) ||
			(this.currentUser.hasScopedAbilities(['view_time_entries'], model) && (timeEntryModel.agentId == this.currentUser.userId))
		);
	}

	getTaskPermissions(model) {
		return {
			manageTasks: this.currentUser.hasScopedAbilities(['manage_release_tasks'], model),
			editDependency: this.currentUser.hasScopedAbilities(['edit_release_tasks_dependency'], model),
			reorder: this.currentUser.hasScopedAbilities(['reorder_release_tasks'], model),
		};
	}

	closedEntity(model) {
		return model.currentStatus === RELEASE_STATUS_ID_BY_VALUE['COMPLETED'];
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
				notes: {
					create: permissions.canView,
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
