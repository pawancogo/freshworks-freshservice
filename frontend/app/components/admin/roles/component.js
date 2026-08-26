import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import { handleException } from 'freshservice/utils/roles-utils';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { getStickyTopOffset } from 'freshservice/utils/common';
import { later } from '@ember/runloop';
import { checkIfDOMVisibleOnScreen } from 'freshservice/utils/dom-utils';

const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(roles) {
		let loadedAny = roles.get('length') > 0;
		this.canLoadMore = loadedAny;
		let meta = roles.get('meta');
		if (typeof meta?.co_pilot_lic_count !== 'undefined') {
			window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_copilot_lic_count = meta.co_pilot_lic_count;
			window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_copilot_used_lic_count = meta.used_co_pilot_count;
		}
	}
});

export default class RolesComponent extends Component {
	@service infinity;
	@service intl;
	@service flashMessages;
	@service router;
	@service currentUser;
	@service currentAccount;
	@tracked roles = [];
	@tracked selectedRole;
	@tracked roleToDelete;
	@tracked showRoleAgentsModal = false;
	@tracked showDeleteRoleModal = false;
	activeTab = this.router.currentRoute.queryParams.type || 'admin';
	globalWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;

	get stickyTop() {
		return getStickyTopOffset(64);
	}

	get breadcrumbs() {
		return [{
			title: this.intl.t('fs.common.roles'),
			testId: 'roles-title'
		}]
	}

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	constructor() {
		super(...arguments);
		this.loadRoles.perform();
	}

	@(task(function * () {
		this.roles = yield this.infinity.model('role', {}, ExtendedInfinityModel);
	})) loadRoles;

	get showAgentsCount() {
		return this.currentUser.hasAbility('view_agents', GLOBAL_WORKSPACE_DISPLAY_ID);
	}

	get manageRoles() {
		return this.currentUser.hasAbility('manage_roles', GLOBAL_WORKSPACE_DISPLAY_ID);
	}

	@action
	loadMoreroles(roles) {
		if(roles.canLoadMore) {
			this.infinity.infinityLoad(roles).then(() => {
				/**
				 * Note:  Temporary workaround for the bug #FS-195132, until react version of this module is in GA
				 * 
				 * If the infinity scroll's loader is visible even after triggering pagination, 
				 * we manually trigger pagination until the loader is no longer visible or pagination is no longer possible.
				 */
				if(roles.canLoadMore) {
					later(() => {
						const loaderDom = document.querySelector('.roles-list .infinity-loader .loader-container');
						const loaderDomVisibleOnScreen = checkIfDOMVisibleOnScreen(loaderDom);
						if(loaderDomVisibleOnScreen) {
							this.loadMoreroles(this.roles);
						}
					}, 50);
				}
			});
		}
	}

	@action
	showRoleAgents(role) {
		this.selectedRole = role;
		this.showRoleAgentsModal = true;
	}

	@action
	showDeleteRoleConfirmModal(role) {
		this.roleToDelete = role;
		this.showDeleteRoleModal = true;
	}

	@action
	deleteRole() {
		this.showDeleteRoleModal = false;
		let roleName = this.roleToDelete.name;
		this.roleToDelete.deleteRecord();
		this.roleToDelete.save().then(() => {
			this.roles = this.roles.filter(role => role.name !== roleName);
			this.flashMessages.success(this.intl.t('fs.roles.delete_success_msg', {name: roleName}));
		}).catch(e => {
			handleException({
				errors: e.errors,
				fallbackLocaleKey: 'fs.roles.delete_failure_message',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		});
	}
}
