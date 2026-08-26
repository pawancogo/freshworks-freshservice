import Component from "@glimmer/component";
import { inject as service } from '@ember/service';
import { action } from "@ember/object";

const MIN_BREADCRUMB_COUNT_TO_SHOW_IN_UI = 3;

export default class UiComponentLongBreadcrumbs extends Component {
	@service currentAccount;

	/**
	 * Initialize the generic ellipsis tooltip system for this breadcrumb container.
	 * This will automatically handle all breadcrumb items with data-ellipsis-tooltip attributes.
	 */
	@action
	initializeBreadcrumbTooltips(element) {
        /* istanbul ignore next */
		if (!element) return;

		// Wait a bit for content to be fully rendered
		setTimeout(() => {
			window.initializeEllipsisTooltips && window.initializeEllipsisTooltips({
				containers: ['.ember-breadcrumbs.long-breadcrumbs'],
				targetElements: ['.breadcrumb-item', '[data-ellipsis-tooltip]'],
				tooltipOptions: {
					placement: 'bottom',
					delay: [200, 0],
					arrow: true
				}
			});
			
		}, 100);
	}

	get isAdminPage() {
		return this.args.isAdminPage;
	}

	// TODO [CLEANUP_CLASSIC_UI]: Remove this & isModernPage method when classic UI is removed
	// This is a temporary fix to ensure that the dropdown is not shown on classic UI pages
	get shouldShowDD() {
		return this.isActive && (this.isModernPage || this.args.forceShow);
	}

	get isSwitcherEnabled() {
		return this.currentAccount.hasTempFeature('emb_modern_ui_switcher');
	}

	get isModernPage() {
		return this.isSwitcherEnabled && window?.USER_ATTRIBUTES?.agent.preferences?.classic_ui_enabled === false;
	}

	get isActive() {
		const breadcrumbLength = this.args.breadcrumbs?.length ?? 0;
		if (this.isAdminPage) {
			return breadcrumbLength + 1 > MIN_BREADCRUMB_COUNT_TO_SHOW_IN_UI;
		}
		return breadcrumbLength > MIN_BREADCRUMB_COUNT_TO_SHOW_IN_UI;
	}

	get breadCrumbClass() {
		return this.args.breadCrumbClass;
	}

	get lastTwoBreadcrumbs() {
		let breadcrumbs = [...this.args.breadcrumbs];
		return  breadcrumbs.splice(-2);
	}

	get ddBreadcrumbs() {
		let ddBreadcrumbs = [...this.args.breadcrumbs];
		if (this.isAdminPage) {
			return ddBreadcrumbs.splice(0, ddBreadcrumbs.length-2);
		}
		return ddBreadcrumbs.splice(1, ddBreadcrumbs.length-3);
	}

	get breadcrumbs() {
		return this.shouldShowDD ? this.lastTwoBreadcrumbs : this.args.breadcrumbs;
	}

	get lastIndex() {
		return this.breadcrumbs.length - 1;
	}

}
