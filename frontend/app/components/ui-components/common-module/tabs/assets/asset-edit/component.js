import Component from '@glimmer/component';
import { inject as service  } from '@ember/service';
import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { TOASTR_TIMEOUT } from 'freshservice/constants/common/details/tabs/assets';

export default class EntityDetailsAssetEditComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;
	@service store;
	@service moment;

	@tracked fetchedAssetDetails = null;

	constructor() {
		super(...arguments);
		this.fetchAssetDetails.perform(this.args.linkedAsset);
	}

	@(task(function * (linkedAsset) {
		yield this.fetch.request(`fulfill_service_request/${linkedAsset.id}`)
				.then(data => {
					this.store.pushPayload({ 'assets': data.fulfilled_asset});
					this.fetchedAssetDetails = this.store.peekRecord('asset', data.fulfilled_asset.id);
				})  
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
				})
	}).drop()) fetchAssetDetails;

	@action
	onEditAssetModalClose() {
		this.fetchedAssetDetails.rollbackAttributes();
	}
}
