import Component from '@glimmer/component';
import TimeUtil from 'freshservice/utils/time-util';

import { inject as service } from '@ember/service';

export default class TPCard extends Component {

	@service intl;
	@service moment

	get issue() {
		return this.args.issue;
	}

	get issueLabel() {
		return `${this.issue.subject} #${this.issue.human_display_id}`;
	}

	get isTicket() {
		return this.args.issueTab.module === 'tickets';
	}

	get isOverdue() {
		return this.issue.due_by
			? this.moment.moment(this.issue.due_by).isBefore(this.moment.moment(new Date()))
			: false;
	}

	get issueNavigationURL() {
		let id = this.issue.human_display_id.split('-')[1];

		return this.isTicket 
			? `a/tickets/${id}`
			: `itil/problems/${id}`;
	}

	get createdAt() {
		let createdAt = TimeUtil.getRelativeDateFromNow(this.issue.created_at, this.moment);

		return this.isTicket 
			? `${createdAt},`
			: createdAt;
	}

	get dueDate() {
		let dueBy = TimeUtil.getRelativeDateFromNow(this.issue.due_by, this.moment, true);

		return this.isOverdue
			? this.intl.t('fs.assets.relationship_map.details_modal.overdue_by', {due_by: dueBy})
			: this.intl.t('fs.assets.relationship_map.details_modal.due_in', {due_in: dueBy});
	}
	
}
