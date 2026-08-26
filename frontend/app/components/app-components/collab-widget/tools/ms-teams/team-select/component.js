import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import RSVP from 'rsvp';
export default class TeamSelect extends Component {
	@tracked teams;

	@service flashMessages;
	@service collaboration;
	@service intl;

	addBotLink = 'https://teams.microsoft.com/l/app/f1f1c9fe-bc63-4b4b-8cfc-472108147118?source=app-details-dialog';

	constructor() {
		super(...arguments);
		this.loadTeamList();
	}

	async loadTeamList() {
		this.teams = new RSVP.Promise((resolve, reject) => {
			this.collaboration.getGroupParents({
				tool: "ms_teams"
			}).then((teams) => {
				resolve(teams)
			}).catch(err => {
				this.flashMessages.danger(err);
				reject()
			})
		});
	}

	@action
	onTeamChange() {
		this.args.teamChangeCallback && this.args.teamChangeCallback();
	}

}
