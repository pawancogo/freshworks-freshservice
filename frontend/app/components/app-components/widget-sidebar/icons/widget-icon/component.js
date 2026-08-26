import Component from '@glimmer/component';
import { inject as service } from "@ember/service";
import { action } from '@ember/object';

export default class AppComponentsWidgetSidebarIconsWidgetIconComponent extends Component {
	tooltipDelay = 100;
	tooltipSide = "left";

	@service intl;
	@service widgetsSidebar;

	get customTooltipText() {
		return this.args.widget.customTooltipText;
	}

	get translatedDefaultTooltipText() {
		const translatedContent = this.customTooltipText || this.intl.t(this.args.widget.tooltipText);
		return translatedContent;
	}

	get isSelected() {
		return (this.widgetsSidebar.selectedWidget === this.args.widget.widgetId) ? 'selected-widget-icon-border' : '';
	}

	@action
	openWidget() {
		this.widgetsSidebar.triggerWidgetIcon(this.args.widget);
	}
}
