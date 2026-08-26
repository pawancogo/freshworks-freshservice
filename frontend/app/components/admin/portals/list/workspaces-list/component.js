import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import InfinityModel from 'ember-infinity/lib/infinity-model';

const WORKSPACE_PER_PAGE = 30;

const ExtendedInfinityModel = InfinityModel.extend({
	afterInfinityModel(data) {
		this.canLoadMore = !!data.meta?.next;
	}
});

export default class AdminPortalsListWorkspacesList extends Component {
	@reads('args.portal') portal;

	@tracked workspacesList;

	@service flashMessages;
	@service intl;
	@service infinity;

	@task(function* () {
		this.workspacesList = yield this.infinity.model('workspace', {
			perPage: WORKSPACE_PER_PAGE,
			totalPagesParam: 'meta.total_count',
			adapterOptions: {
				modulePlural: 'portals',
				moduleId: this.portal.id
			}
		}, ExtendedInfinityModel).catch(() => {
			this.handleInfinityError();
		});
	}).drop()
	loadWorkspaces;

	constructor() {
		super(...arguments);
		this.loadWorkspaces.perform();
	}

	@action
	handleInfinityError() {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		this.args?.onError();
	}

	@action
	canShowEmailSettingsInfo(workspace) {
		return this.args.canShowEmailSettings && !workspace.emailSettings.contact_access_removed;
	}
}
