import Component from '@glimmer/component';
import {inject as service} from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
export default class ViewMoreEntityListComponent extends Component {

	@tracked entityList;
	@tracked page = 1;
	@tracked initiallyLoaded = false;
	@tracked totalItems;

	@service router;
	@service intl;
	@service store;
	@service currentUser;


	constructor() {
		super(...arguments);
		this.fetchEntityItems.perform();
	}

	get params() {
		let route = this.router?.currentRoute;
		let isIframe = route?.queryParams?.iframe;
		return isIframe ? route?.queryParams : { iframe: isIframe, changeId: route?.parent?.params?.change_id };
	}

	perPage = this.args.perPage || 30;

	get canEdit() {
		return this.currentUser.hasAbility('edit_changes');
	}

	@(task(function * () {
		try {
			this.entityList = yield this.store.query(this.args.entity.model, {
				adapterOptions: {
					changeId: this.params?.changeId
				},
				page: this.page,
				per_page: this.perPage
			}).then(res => {
				this.totalItems = res.meta.count;
				return res;
			});
			this.initiallyLoaded = true;
		} catch {
			this.args.showToasterMsg(this.intl.t('fs.errors.something_went_wrong'), 'error');
		}
	}).drop()) fetchEntityItems;

	@action
	onPageChange(page) {
		this.page = page;
		this.fetchEntityItems.perform();
	}

	willDestroy() {
		super.willDestroy(...arguments);

		// in ember, the outer list becomes empty as we remove all records
		if(this.params?.iframe) {
			this.store.unloadAll(this.args.entity.model);
		}
	}
}
