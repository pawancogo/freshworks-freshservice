import { inject as service } from '@ember/service';
import Component from '@glimmer/component';
import { ROLE_TYPE_ID_TEXT_MAP } from 'freshservice/constants/admin/roles/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { getStickyTopOffset } from 'freshservice/utils/common';

export default class RoleComponent extends Component {
	@service currentUser;
	@service currentAccount;
	@service intl;
	globalWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
	
	get defaultRole() {
		return this.args.model.default && this.args.page !== 'clone';
	}

	get readOnly() {
		if (this.defaultRole) {
			return true;
		}
		return !this.currentUser.hasAbility('manage_roles', this.globalWorkspaceId);
	}

	get readOnlyMessage() {
		return this.defaultRole ? 'fs.roles.default_role_edit' : 'fs.roles.read_only_role_message';
	}

	get type() {
		return ROLE_TYPE_ID_TEXT_MAP[this.args.model.roleType];
	}

	get stickyTop() {
		return getStickyTopOffset(64);
	}

	get breadcrumbs() {
		return [
			{
				title: this.intl.t('fs.common.roles'),
				testId: 'roles-title',
				linkToPjax: {
					transitionTo: {
						name: "admin.roles.index"
					}
				}
			},
			{
				title: this.args.page === 'edit' ? this.intl.t('fs.roles.edit_role') : this.intl.t('fs.roles.new_role'),
				testId: this.args.page === 'edit' ? 'edit-role' : 'new-role'
			}
		]
	}

	constructor() {
		super(...arguments);
	}
}
