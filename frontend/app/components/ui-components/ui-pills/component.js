import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

// Setting default as one as all pills in tables will use this configuration
const DEFAULT_MAX_DISPLAY_COUNT = 1;

export default class UiPills extends Component {
	@tracked showRemainingPills = false;

	get maxDisplayCount() {
		if (this.args.column) {
			// UI Pills used inside table
			return this.args.column.maxDisplayCount || DEFAULT_MAX_DISPLAY_COUNT;
		}
		return this.args.maxDisplayCount || DEFAULT_MAX_DISPLAY_COUNT;
	}

	get pillsToShow() {
		let value = this.args.value;
		return (value && value?.length)
			? value.slice(0, this.maxDisplayCount)
			: [];
	}

	get pillsToShowOnHover() {
		let value = this.args.value;
		return (value && value?.length)
			? value.slice(this.maxDisplayCount, value.length)
			: [];
	}

	// Returning remaining pill count if it is greater than the max display count
	get remainingPillCount() {
		let value = this.args.value;
		let remainingPillCount = (value && value?.length) - this.maxDisplayCount;

		return remainingPillCount > 0 ? remainingPillCount : false;
	}

	@action
	toggleRemainingPills(shouldShow) {
		this.showRemainingPills = shouldShow;
	}
}
