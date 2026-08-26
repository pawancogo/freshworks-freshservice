import Component from "@glimmer/component";
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { setProperties, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { DKIM_STATUSES, URLS, PER_PAGE } from 'freshservice/constants/admin/email/dkim';

const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(dkimConfigs) {
		this.canLoadMore = dkimConfigs.meta.has_next;
	}
});
export default class AdminEmailDkimContentComponent extends Component {
	@service infinity;
	@service intl;
	@service fetch;
	@service flashMessages;

	@tracked dkimConfigs = A([]);
	@tracked dkimRemoveModal = false;
	@tracked currentDkimId;

	GET_STARTED_STATE = DKIM_STATUSES.GET_STARTED_STATE;
	UNVERIFIED_STATE = DKIM_STATUSES.UNVERIFIED_STATE;
	VERIFIED_STATE = DKIM_STATUSES.VERIFIED_STATE;
	SETUP_URL = URLS.SETUP_URL;

	constructor() {
		super(...arguments);
		this.fetchDkimConfigs.perform();
	}

	@action
	loadMoreDkimConfigs(dkimConfigs) {
		if(dkimConfigs.canLoadMore) {
			this.infinity.infinityLoad(dkimConfigs);
		}
	}

	setCurrentDkimConfigId(dkimConfigId) {
		this.currentDkimId = dkimConfigId;
	}


	getDkimIndex(dkimConfigId) {
		return this.dkimConfigs.content.findIndex((dkim) => dkim.id === dkimConfigId);
	}

	@action
	openRemoveModal(dkimConfigId) {
		this.setCurrentDkimConfigId(dkimConfigId);
		this.dkimRemoveModal = true;
	}

	@(task(function* () {
		try {
			this.dkimConfigs = yield this.infinity.model('dkim-config', { perPage: PER_PAGE }, ExtendedInfinityModel);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable())
	fetchDkimConfigs;

	@(task(function* (dkimConfigId) {

		this.setCurrentDkimConfigId(dkimConfigId);

		let params = { 'id': dkimConfigId };
		let response = yield this.fetch.request('dkim-configs', {
			method: 'POST',
			body: params
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		if(response?.dkim_config) {
			let dkimConfigIndex = this.getDkimIndex(dkimConfigId);
			if(dkimConfigIndex >= 0) {
				setProperties(this.dkimConfigs.content.objectAt(dkimConfigIndex), {
					status: response.dkim_config.status,
					dkim_config: response.dkim_config.dkim_config,
					expandOnInit: true,
					showUnverifyBanner: false
				});
			}
		}
	}).restartable())
	createDkimConfig;

	@(task(function* (dkimConfigId) {
		this.setCurrentDkimConfigId(dkimConfigId);

		let dkimConfigIndex = this.getDkimIndex(dkimConfigId);

		if(dkimConfigIndex >= 0 && !this.dkimConfigs.content[dkimConfigIndex].dkim_config) {
			yield this.fetch.request(`dkim-configs/${dkimConfigId}`, {
				method: 'GET'
			}).then((response) => {
				this.dkimConfigs.content[dkimConfigIndex].dkim_config = response?.dkim_config.dkim_config;
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		}
	}).restartable())
	showDkimConfig;

	@(task(function* (dkimConfigId) {
		this.setCurrentDkimConfigId(dkimConfigId);

		let response = yield this.fetch.request(`dkim-configs/${dkimConfigId}/verify`, {
			method: 'PUT'
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		if(response) {
			let dkimConfigIndex = this.getDkimIndex(dkimConfigId);
			if(dkimConfigIndex >= 0) {
				let showUnverifyBanner = (response.status === this.UNVERIFIED_STATE);
				setProperties(this.dkimConfigs.content.objectAt(dkimConfigIndex), {
					status: response.status,
					dkim_config: response.dkim_config,
					showUnverifyBanner: showUnverifyBanner 
				});
				if(!showUnverifyBanner) {
					this.flashMessages.success(this.intl.t('fs.module_admin.email.configs.dkim.verification_successful'));
				}
			}
		}
	}).restartable())
	verifyDkimConfig;

	@(task(function* (dkimConfigId) {
		this.setCurrentDkimConfigId(dkimConfigId);

		yield this.fetch.request(`dkim-configs/${dkimConfigId}`, {
			method: 'DELETE'
		}).then(() => {
			let dkimConfigIndex = this.getDkimIndex(dkimConfigId);
			if(dkimConfigIndex >= 0) {
				setProperties(this.dkimConfigs.content.objectAt(dkimConfigIndex), {
					status: this.GET_STARTED_STATE,
					dkim_config: null
				});
				this.dkimRemoveModal = false;
				this.flashMessages.success(this.intl.t('fs.module_admin.email.configs.dkim.remove_success'));
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			return;
		});

	}).restartable())
	removeDkimConfig;
}

