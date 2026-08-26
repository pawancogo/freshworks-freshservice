import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { openUrl} from "freshservice/utils/common";

export default class AdminModuleWorkspacesSignupComponent extends Component {
	@service currentAccount;
	@service workspaces;

	@tracked showLoader = false;

	@action
	handleServiceSelection(isServiceWithinOrg){
		let param;
		this.showLoader = true;
		if(isServiceWithinOrg) {
			param = { msp: false, template_type: 'it', cloud_type: 'esm' };
		} else {
			param = { msp: true, plan: 'msp' };
		}
		this.workspaces.signupWorkspace(param).then(()=>{
			openUrl('a/dashboard');
		});
	}
}
