import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class UiComponentsSimpleCarouselComponent extends Component {
	@service simplePoll;

	pollInstance = null;

	@tracked
	currentTab = 0;

	constructor() {
		super(...arguments);
		this.initCarouselTask(this.args);
	}

	initCarouselTask({ carouselSize = 1, carouselTimeInS = 30 }) {
		if (this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
		const _instance = this.simplePoll.startPolling(() => {
			this.currentTab = (this.currentTab + 1) % carouselSize;
		}, null, carouselTimeInS * 1000);
		this.pollInstance = _instance;
	}

	@action setCurrentTab(val) {
		this.currentTab = +val;
		if (this.args.restartOnSet) this.initCarouselTask(this.args);
	}

	willDestroy() {
		super.willDestroy();
		this.simplePoll.stopPolling(this.pollInstance);
	}
}
