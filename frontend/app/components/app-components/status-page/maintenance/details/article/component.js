import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import TimeUtil from 'freshservice/utils/time-util';

export default class AppComponentsStatusPageMaintenanceDetailsSummaryArticleComponent extends Component {
	@service agentsGroups;
	@service intl;
	@service moment;

	@tracked createdBy;

	constructor() {
		super(...arguments);
		this.fetchCreatedBy.perform();
	}

	get createdOn() {
		return TimeUtil.formatDate(this.args.statusMaintenance.createdAt, 'MMM D, h:mm A', this.moment)
	}

	/** fetching agent details */
	@(task(function* () {
		if (this.agentsGroups.isRunning) {
			yield this.agentsGroups.taskInstance;
		}
		const agent = this.agentsGroups.agents?.find(
			(agent) => parseInt(agent.id) === this.args.statusMaintenance.userId
		);
		this.createdBy = agent ? agent : {
			forgottenUser: true,
			displayName: this.intl.t('collab_widget.email.forgotten_user_text')
		};

	}).drop())
	fetchCreatedBy;
}
