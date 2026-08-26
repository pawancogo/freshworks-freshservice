import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { classNameBindings } from '@ember-decorators/component';
import { computed } from '@ember/object';

import {
	APPROVALSTATUS,
	APPROVALSTATUSBYKEY,
	} from 'freshservice/constants/purchase-orders/details';


@classNameBindings('indicatorType')
export default class CustomPopup extends Component {
	@service intl;

	@computed
	get indicatorType() {
		let approvalKey = APPROVALSTATUSBYKEY[this.args.approvalStatus];
		return `${approvalKey}-indicator`;
	}

	@computed
	get indicatorIcon() {
		let approvalKey = APPROVALSTATUSBYKEY[this.args.approvalStatus];
		return APPROVALSTATUS[approvalKey].icon;
	}


	@computed
	get indicatorText() {
		let approvalKey = APPROVALSTATUSBYKEY[this.args.approvalStatus];
		return this.intl.t(`fs.common.approval.status.${approvalKey}`);
	}
}
