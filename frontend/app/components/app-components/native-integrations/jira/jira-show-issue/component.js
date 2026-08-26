import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { URL_END_POINTS } from 'freshservice/constants/mkp-integrations/jira';
import { JIRA, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/common';
import { scrollToAccordionContainer } from 'freshservice/utils/common';
export default class NativeIntegration extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;

	setJiraIssueObject = this.args.setJiraIssueObject;
	scrollToContainer = scrollToAccordionContainer;

	get jiraWidgetId() {
		return WIDGET_ID_BY_NAME[JIRA];
	}

	get strikeThrough() {
		let statusName = this.args.jiraIssueObject.fields?.status?.name;
		return ['Resolved', 'Closed'].includes(statusName);
	}

	get appTitle() {
		return this.args.widgetData?.app_info?.configs?.title || this.intl.t('fs.integrations.jira.head_title');
	}

	@action
	async unLinkIssue() {
		let integratedResource = this.args.widgetData.app_info.integrated_resources[0];
		let bodyJson = {
			id : integratedResource.id,
			remote_key: this.args.jiraIssueObject.key
		};
		let options = {
			method: URL_END_POINTS.unlinkSourceUrl.method,
			body: bodyJson
		};
		let isPublicUrl = false;
		let endpoint = URL_END_POINTS.unlinkSourceUrl.rest_url;

		try {
			await this.fetch.request(endpoint, options, isPublicUrl);
			this.args.setJiraIssueObject(null);
			this.flashMessages.success(this.intl.t('fs.integrations.jira.issue_unlinked_successfully'));
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	async deleteIssue() {
		if(this.args.widgetData.app_info === undefined || this.args.widgetData.app_info.integrated_resources === undefined || this.args.widgetData.app_info.integrated_resources.length === 0){
			return;
		}
		let integratedResource = this.args.widgetData.app_info.integrated_resources[0];
		let bodyJson = {
			id : integratedResource.id,
			remote_integratable_id: this.args.jiraIssueObject.key,
			deleteSubtasks: true //To-Do: Confirm if this is being used.
		};

		let options = {
			method: URL_END_POINTS.deleteSourceUrl.method,
			body: bodyJson
		};
		let isPublicUrl = false;
		let endpoint = this.intl.formatMessage(URL_END_POINTS.deleteSourceUrl.rest_url, {
			id: integratedResource.id
		});


		try {
			//Existing backend implementation returns status as 1.
			let resp = await this.fetch.request(endpoint, options, isPublicUrl);
			if(resp.status) {
				this.args.setJiraIssueObject(null);
				this.flashMessages.success(this.intl.t('fs.integrations.jira.issue_deleted_successfully'))
			} else {
				this.flashMessages.danger(resp.error);
			}
			
		} catch(err) {
			let errMsg = this.intl.t('fs.errors.something_went_wrong');
			if(err?.json_data?.errorMessages?.[0])  errMsg = err.json_data.errorMessages[0];
			this.flashMessages.danger(errMsg);
			return;
		}
	}

}