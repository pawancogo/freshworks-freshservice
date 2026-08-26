import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { getStickyTopOffset } from 'freshservice/utils/common';

export default class AppLayoutPageTitle extends Component {
	@service currentAccount;
	@service currentUser;

	isSticky = true;

	constructor() {
		super(...arguments);
	}

	get stickyTop() {
		return getStickyTopOffset();
	}

	@action
	updateStickyState() {
		this.args.updateStickyState(this.args.stickyState);
		this.args.onStickStateChangeCB?.();
	}

	willDestroy() {
		super.willDestroy(...arguments);
	}
}
