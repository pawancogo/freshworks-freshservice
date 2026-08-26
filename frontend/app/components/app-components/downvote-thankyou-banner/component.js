import { action } from '@ember/object';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

export default class FeedbackButtons extends Component {
  @tracked canShowThankyouBanner = false;

  @action
  canShowBanner() {
    this.canShowThankyouBanner = this.args.canShowFeedbackThankyouBanner;
		setTimeout(() => {
			this.canShowThankyouBanner = false;
		}, 2000);
	}
}