import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

/**
 * This component used to render the embed item
 * @param embed<status-page/embed Model>
 * @param embedConfig<Object> config of the embed
 * @param statusPage<Object> statusPage object
 */
export default class AdminStatusPageEmbedsListItemComponent extends Component {
	@service agentsGroups;
	@service intl;

	@reads('args.embed') embed;

	@tracked updatedByUser;

	constructor() {
		super(...arguments);
		this.setUpdatedByUser();
	}

	get embedCode() {
		return this.embed.embedCode(this.args.statusPage.statusPageUrl);
	}

	setUpdatedByUser() {
		const agent = this.agentsGroups.getAgent(+this.embed.updatedBy);
		this.updatedByUser = agent
			? agent
			: {
					forgottenUser: true,
					displayName: this.intl.t('fs.common.forgotten_user')
			  };
	}
}
