import Component from '@glimmer/component';
import { reads } from 'macro-decorators';

const MAX_PERCENTAGE = 100;
const ANIMATION_DURATION = '1s';
const NUM_VALUE_FOR_UNLIMITED = -1;
const PROGRESS_PERCENTAGE_FOR_UNLIMITED = 50;

export default class progressBar extends Component {

	@reads('args.data.progress') progress;

	@reads('args.data.total') total;

	get maxPercentage() {
		return `${MAX_PERCENTAGE}%`;
	}

	get isUnlimited() {
		return this.total === NUM_VALUE_FOR_UNLIMITED;
	}

	get showOverFlow() {
		return (this.total < this.progress) && !this.isUnlimited;
	}

	get animationDuration() {
		return ANIMATION_DURATION;
	}

	get progressPercentage() {

		let percentage = this.total > this.progress
			? (this.progress / this.total) * 100
			: (this.total / this.progress) * 100
		
		return this.isUnlimited
			? `${PROGRESS_PERCENTAGE_FOR_UNLIMITED}%`
			: `${percentage}%`;
		
	}
}
