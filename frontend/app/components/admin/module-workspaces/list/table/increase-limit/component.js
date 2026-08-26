import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { FEEDBACK_URL } from 'freshservice/constants/app-components/feedback-form';

const WORKSPACE_LIMIT = 25; 

export default class AdminModuleWorkspacesListTableComponent extends Component {
	@service fetch;
	@service intl;
	@service currentUser;
	@tracked noOfWs;
	@tracked reason;
	@tracked isSuccess; // Success screen
	@tracked isFailure; // Failure screen
	workspaceLimit = WORKSPACE_LIMIT;

	afterSubmitConfig = {
		success: {
			imageUrl: '/a/assets/images/module-workspaces/sent-request.svg',
			heading: this.intl.t('fs.workspaces.successful_ws_inc_req.point_1'),
			subHeading: this.intl.t('fs.workspaces.successful_ws_inc_req.point_2')
		},
		failure: {
			imageUrl: '/a/assets/images/module-workspaces/error-state.svg',
			heading: this.intl.t('fs.workspaces.non_successful_ws_inc_req.point_1'),
			subHeading: ''
		}
	};

	@task(function* () {
		try {
			const message = `${this.reason} \n ${this.intl.t('fs.workspaces.number_ws_required')} : ${this.noOfWs}`
			const options = {
				method: 'POST',
				body  : {
					feedback_msg: message.trim(),
					feedback_subject: "[WS Limit Extension]:",
					feedback_mail_type: 'Workspace feedback'
				}
			}
			yield this.fetch.request(FEEDBACK_URL, options, true);
			this.isSuccess = true;
		}
		catch(e) {
			this.isFailure = true;
		}
	}).drop() sendRequest;

	@action
	clearEdits() { // Clearing the form, during DD close
		this.reason = '';
		this.noOfWs = '';
		this.backToEdit();
		return true;
	}

	@action
	backToEdit() { // Used when user hits "Try again"
		this.isSuccess = false;
		this.isFailure = false;
	}

	@action
	increaseLimit() { // Submit action
		this.sendRequest.perform();
	}
}
