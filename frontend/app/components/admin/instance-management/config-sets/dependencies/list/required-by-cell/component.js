import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

export default class InstanceManagementConfigSetsDependenciesListRequiredByCellComponent extends Component {
	@service flashMessages;
	@service fetch;
	@service intl;

	@tracked references = {};
	@tracked hasReferences = false;
	wsPrefix = workspaceUrlPrefix(true);

	constructor() {
		super(...arguments);
	}

	@action
	fetchReferences(){
		if(this.references.length) return;

		this.fetch.request(`${this.wsPrefix}/instance-management/config-sets/${this.args.row.config_set_id}/view-references?config_set_item_id=${this.args.row.id}`).then((data) => {
			this.references = data || {};
			this.hasReferences = true;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}
}
