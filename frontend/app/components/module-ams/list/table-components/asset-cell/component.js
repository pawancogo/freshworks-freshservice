import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { calculateDropdownField } from 'freshservice/utils/common';
import { getRelatedServices } from 'freshservice/utils/ams-utils';

/**
 * This component is used to display assets field in table
 */
export default class ModuleAmsListTableAssetCellComponent extends Component {

	@reads('args.row.assets') assets;
	@reads('assets.firstObject') firstAsset;
	@reads('args.row.businessServiceIdArray') businessServiceIdArray;
	@reads('currentUser.isRtl') isRtl;

	@service workspaces;
	@service('services') servicesService;
	@service currentAccount;
	@service currentUser;
	@service store; // Required to use at getRelatedServices

	get isMultiWsMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get d42BusinessServiceCount() {
		return this.businessServiceIdArray?.length || 0;
	}

	get hasFirstAsset() {
		return !!this.firstAsset;
	}

	get hasMoreAssets() {
		return this.assetsCount > 1;
	}

	get assetsCount() {
		if (this.currentAccount.isD42Enabled) {
			return this.d42BusinessServiceCount;
		}

		return this.assets.length;
	}

	get moreAssetsCount() {
		return this.assetsCount - 1;
	}

	@(task(function* () {
		if (this.currentAccount.isD42Enabled && this.d42BusinessServiceCount) {
			yield getRelatedServices.call(this, this.args.row, this.businessServiceIdArray);
			return;
		}

		if (this.assets.length) {
			yield getRelatedServices.call(this, this.args.row, this.assets);
		}
	}).drop()) getAllServiceDetails;

	@action
	calculatePosition(trigger, content) {
		return calculateDropdownField(trigger, content, this.isRtl, 20);
	}

	@action
	onShowMore(options, event) {
		if (event.target.classList.contains('asset-link')) return false;
		this.getAllServiceDetails.perform();
	}
}
