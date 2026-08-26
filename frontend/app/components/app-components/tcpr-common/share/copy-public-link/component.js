import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { cancel, later } from '@ember/runloop';
import { inject as service } from '@ember/service';

const RESET_COPIED_TEXT_TIMEOUT = 2000;

export default class AppComponentsTcprCommonShareCopyPublicLinkComponent extends Component {
	@service intl;

	@tracked hasCopied = false;

	@action
	onSuccessCopyLink() {
		this.hasCopied = true;
		// reset has copied text
		this.resetLater = later (() => {
			this.hasCopied = false;
		}, RESET_COPIED_TEXT_TIMEOUT);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		cancel(this.resetLater);
	}
}
