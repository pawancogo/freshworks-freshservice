import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class AppComponentsLoginPolicyOrgAdminsComponent extends Component {
	@tracked showOrgAdminList = false;

	@action
	toggleShowOrgAdminList() {
		this.showOrgAdminList = !this.showOrgAdminList;
	}
}
