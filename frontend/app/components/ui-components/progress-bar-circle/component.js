import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class UiComponentsProgressBarCircleComponent extends Component {
	@tracked isBannerVisible = !localStorage.getItem(this.args.localStorageKey) ? true : false;
	@tracked isNotCollapsed = false;
	debounceTimer = null;

	get percentage() {
		const { wsLength, wsTotal } = this.args;
		let rawPercentage = (wsLength / wsTotal) * 100;
		if (rawPercentage > 90 && rawPercentage < 100) {
			return 95;
		}
		return Math.ceil(rawPercentage / 10) * 10;
	}

	get progressBarColor() {
		const { wsLength, wsTotal } = this.args;
		return wsLength === wsTotal ? 'var(--color-fill-semantic-error-bold)' : 'var(--color-fill-semantic-success-mild)';
	}

	get progressStyle() {
		return `--progress-value: ${this.percentage}; --progress-color: ${this.progressBarColor};`;
	}

	@action
	toggleBanner() {
		localStorage.setItem(this.args.localStorageKey, this.isBannerVisible);
		this.isBannerVisible = false;
	}

	@action
	toggleCollapsed(flag) {
		if (!this.isBannerVisible) {
			clearTimeout(this.debounceTimer);
			this.debounceTimer = setTimeout(() => {
				this.isNotCollapsed = flag;
			}, 200); 
		}
	}
}
