import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

import { ITEM_TYPE_MAPPING_KEY_BY_VALUE } from 'freshservice/constants/service-requests/common';

export default class ReqItemInfo extends Component {
	@service currentAccount;

	currency = this.currentAccount.currencySymbol;
	isLoaner = this.args.item.item_type.id == ITEM_TYPE_MAPPING_KEY_BY_VALUE['LOANER'];
	isDocument = this.args.item.item_type.id == ITEM_TYPE_MAPPING_KEY_BY_VALUE['DOCUMENT'];

	get isModernUI() {
		return window.mode === 'modern-ui';
	}
}
