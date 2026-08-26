import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { URLS } from 'freshservice/constants/app-constants';
import TimeUtil from 'freshservice/utils/time-util';
export default class AppComponentsStatusPageUpdatesDetailsUserInfoComponent extends Component {
	@service intl;
	@service agentsGroups;
	@service  moment;

	@tracked userDetails;
	@tracked avatarUrl = '';

	constructor() {
		super(...arguments);
		this.setUserDetails();
	}
	
	get updatedByMsg() {
		let postedOn = TimeUtil.formatDate(this.args.model.postedOn, 'MMM DD hh:mm A', this.moment);
		let profileLink = this.intl.formatMessage(URLS.USER_PROFILE_URL, {
			user: this.args.model.userId,
		});
		return this.intl.t(
			'fs.status_page.tickets.widget.update.incident_updated_by',
			{
				user: this.userDetails.displayName,
				date: postedOn,
				attr: `href="${profileLink}" target="_blank" rel="noopener noreferrer"`,
			}
		);
	}

/**
 * -> Set user details to get the Avatar Profile
 * -> Fetching agent from agentsGroups service with respect to ID : 
 * if agent -> agent else -> Forgotten User
 * -> Fetching avatarUrl of agent if user is present (not forgotten)
*/

	async setUserDetails() {
		const agent = this.agentsGroups.agents?.find(
			(agent) => parseInt(agent.id) === this.args.model.userId
		);
		this.userDetails = agent
			? agent
			: {
					forgottenUser: true,
					displayName: this.intl.t('collab_widget.email.forgotten_user_text'),
			  };
		this.avatarUrl = !this.userDetails.forgottenUser
			? await this.agentsGroups.getAvatarUrl.perform(this.userDetails?.id)
			: '';
	}
}
