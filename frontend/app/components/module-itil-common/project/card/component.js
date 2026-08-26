import Component from '@glimmer/component';
import { inject as service } from "@ember/service";
import { tracked } from '@glimmer/tracking';
import { dasherize } from '@ember/string';
import moment from 'moment';
import { URLS, getProjectKey } from 'freshservice/constants/app-components/project';

export default class AssociationsProjectCard extends Component {
	@service intl;
	@service('project') projectService;
	@tracked projectKey = this.args.model.key;

	constructor() {
		super(...arguments);

		if (this.args.modelName === 'project-task') {
			this.projectKey = getProjectKey(this.args.model.key);
		}
	}

	get dasherizeStatusName() {
		return dasherize(this.args.model.status);
	}

	get dasherizeStatusCategoryName() {
		return dasherize(this.args.model.status_category);
	}

	get overdueCount() {
		let endDate = (this.args.modelName === 'project') ? this.args.model.end_date : this.args.model.due_by;
		return endDate ? Math.max(0, moment().diff(endDate, 'days')) : null;
	}

	get url() {
		let url = (this.args.modelName === 'project') ? URLS.projectUrl : URLS.projectTaskUrl;
		return this.projectService.freshreleaseDomain + this.intl.formatMessage(url, {
			projectID: this.projectKey,
			taskID: this.args.model.key
		});
	}
}
