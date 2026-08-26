import Component from '@glimmer/component';
import { openUrl } from 'freshservice/utils/common';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class VendorIdFields extends Component {
	@service currentAccount;

	get isD42Enabled(){
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	@action
	openVendorUrl(event) {
		event.preventDefault();
		const vendorId = this.args.purchaseOrder.vendor.get('id');		
		const pathName = this.isD42Enabled ? '/itam/core/vendor' : 'vendors';
		openUrl(pathName, vendorId, true);
	}
}