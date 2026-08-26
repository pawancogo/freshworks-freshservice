import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import { getD42DeviceUrl } from 'freshservice/constants/d42';

export default class FulfillRequestAssetCardComponent extends Component {
	@service currentAccount;

	get isD42Enabled() {
		return this.currentAccount.isD42Enabled;
	}

	get assetUrl() {
		return this.isD42Enabled 
			? getD42DeviceUrl(this.args.asset.id)
			: `/cmdb/items/${this.args.asset.id}`;
	}

	get currentAssetQty() {
		return this.args.consumableReqItemQtyDetails[this.args.asset.id];
	}

	get isAssetDisabled() {
		return !isPresent(this.args.consumableReqItemQtyDetails[this.args.asset.id]);
	}
}
