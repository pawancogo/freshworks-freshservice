import Component from '@glimmer/component';
import {inject as service} from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { pluralize } from 'ember-inflector';
export default class DevopsEntityListComponent extends Component {

	@tracked entityList;
	@tracked totalItems;
	@tracked disassociateItem;
	@tracked disassociatePopup = false;

	@service router;
	@service intl;
	@service store;
	@service fetch;

	constructor() {
		super(...arguments);
		this.fetchEntityItems.perform();
	}

	get showViewMore() {
		return this.args.showActionBtn && this.totalItems > 5;
	}

	get showAssociateBtn() {
		return this.args.showActionBtn && this.args.canEdit && this.args.entity.model !== 'pipeline-run';
	}

	get params() {
		let route = this.router?.currentRoute;
		let isIframe = route?.queryParams?.iframe;
		return isIframe ? route?.queryParams : { iframe: isIframe, changeId: route?.parent?.params?.change_id }
	}

	@(task(function* () {
		try {
			this.entityList = yield this.store
				.query(this.args.entity.model, {
					adapterOptions: {
						changeId: this.params?.changeId,
					},
					page: 1,
					per_page: 5,
				})
				.then((res) => {
					this.totalItems = res.meta.count;
					return res;
				});
		} catch {
			this.args.showToasterMsg(this.intl.t('fs.errors.something_went_wrong'), 'error');
		}
	}).drop())
	fetchEntityItems;

	@(task(function* (item) {
			const payload = { disassociate_ids: [Number(item.id)] };
			const url = `changes/${this.params?.changeId}/${pluralize(this.args.entity.model)}/disassociate`;

			yield this.fetch
				.request(url, {
					method: 'POST',
					body: payload,
				})
				.then(() => {
					this.args.showToasterMsg(
						this.intl.t('fs.devops.dissociate_msg'),
						'success'
					);

					// ember
					if(!this.params?.iframe) {
						this.disassociatePopup = false;
					}
				})
				.catch(() => {
					this.args.showToasterMsg(
						this.intl.t('fs.errors.something_went_wrong'),
						'error'
					);
				});
	}).drop())
	disassociateItemTask;

	@action
	onDissociateBtnClick(item, e) {
		e.preventDefault();
		// TODO: need to add UI modal once iframe is removed
		if (this.params?.iframe) {
			if (window.confirm(this.intl.t('fs.devops.dissociate_confimation_msg'))) {
				this.disassociateItemTask.perform(item);
			}
		} else {
			this.disassociateItem = item;
			this.disassociatePopup = true;
		}
	}

	@action
	disassociateItemSubmit() {
		this.disassociateItemTask.perform(this.disassociateItem);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.store.unloadAll(this.args.entity.model);
	}
}
