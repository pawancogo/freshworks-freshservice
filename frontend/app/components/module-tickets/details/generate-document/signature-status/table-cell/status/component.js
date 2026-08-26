import Component from '@glimmer/component';

import { SIGNED, AWAITING, DECLINED } from 'freshservice/constants/admin/document-templates/generate-document';

export default class SignatureStatusTableCellStatusComponent extends Component {

	get bannerType() {
		const state = this.args.row.state;
		let bannerType = '';
		if(state === AWAITING) {
			bannerType = 'warning';
		} else if(state === SIGNED) {
			bannerType = 'success';
		} else if(state === DECLINED) {
			bannerType = 'error';
		}
		return bannerType;
	}
}
