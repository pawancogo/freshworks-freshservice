import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class AdminModuleWorkspacesPrimaryWSTagComponent extends Component {

	@service currentUser;

	@tracked infoTop = 0;
	@tracked infoLeft = 0;
	@tracked showInfo = false;

	primaryWSTagHeight = 28;
	primaryWSPopupWidth = 420;

	@action
	onPrimaryTagHover() {
		const primaryWSTag = document.getElementById('ws-primary-tag');
		const offsetTop = +this.args.offsetTop || 0;
		this.infoTop = primaryWSTag.offsetTop + (offsetTop + this.primaryWSTagHeight) + Math.abs(document.body.getBoundingClientRect().top);
		if(this.currentUser.isRtl) {
			this.infoLeft = (primaryWSTag.offsetLeft - this.primaryWSPopupWidth) + primaryWSTag.offsetWidth;
		} else {
			this.infoLeft = primaryWSTag.offsetLeft + 4;
		}
		this.showInfo = true;
	}
}
