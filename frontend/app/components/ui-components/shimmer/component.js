import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';

export default class UiComponentsShimmerComponent extends Component {
	@service intl;

	shimmerType = this.args.type || 'default';
	repeatCount = this.args.count || 1;

	get isLoading() {
		return isPresent(this.args.isLoading) ? this.args.isLoading : true;
	}

	// Title while the content is loading
	get loadingTitle() {
		return this.args.loadingTitle || this.intl.t('fs.common.loading_content');
	}

	// Title when content has completed loading
	get title() {
		return this.args.title || this.intl.t('fs.common.content_ready');
	}

	get ariaLabel() {
		return this.args.isLoading ? this.loadingTitle : this.title;
	}

	/**
	 * @returns {String} - color class name for shimmer loader
	 * In some of the cases where Shimmer loader's BG is same as the container BG,
	 * shimmer is not visible. In such cases, we can pass the colorType as `dark`
	 * to add Dark Color Shimmers or other color shimmers
	 */
	get colorClass(){
		let colorType = this.args.colorType;
		return colorType ? `shimmer-loader-${colorType}` : '';
	}
	// to get the UI mode either classic or modern
	get isModernUI() {
		return window.mode === 'modern-ui';
	}
}
