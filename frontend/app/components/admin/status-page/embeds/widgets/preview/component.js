import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import {
	WIDGET_STYLES,
	WIDGET_POSITIONS,
	POPUP_CLASS_MAPPING,
} from 'freshservice/constants/admin/status-page/embeds/widgets';
export default class AdminStatusPageEmbedsWidgetsPreviewComponent extends Component {
	@reads('args.model') widgetModel;
	@reads('args.model.settings') widgetSettings;
	@reads('args.model.settings.position') position;
	@reads('args.model.settings.incident_text_color') incidentTextColor;
	@reads('args.model.settings.maintenance_text_color') maintenanceTextColor;
	@reads('args.model.settings.incident_bg_color') incidentBgColor;
	@reads('args.model.settings.maintenance_bg_color') maintenanceBgColor;

	@tracked widgetClass;
	@tracked previewContainerClass;

	cssKeys = [
		'incident_text_color',
		'maintenance_text_color',
		'incident_bg_color',
		'maintenance_bg_color',
	];

	getCssVariableName(key) {
		return `--freshstatus-embeds-${key.replaceAll('_', '-')}`;
	}

	applyColors(element) {
		this.cssKeys.forEach((key) => {
			element.style?.setProperty(
				this.getCssVariableName(key),
				this.widgetSettings[key]
			);
		});
	}

	/**
	 * Set the top and bottom properties of the banner according to the position
	 * Based on the position, the container should remove its border radius
	 */
	setBannerStyles() {
		if (this.position === WIDGET_POSITIONS.TOP) {
			this.previewContainerClass = 'banner-top-preview-container';
			this.widgetClass = 'banner-top';
		} else if (this.position === WIDGET_POSITIONS.BOTTOM) {
			this.previewContainerClass = 'banner-bottom-preview-container';
			this.widgetClass = 'banner-bottom';
		}
	}

	/**
	 * Set the top/bottom/left/right properties based on the position
	 */
	setPopupStyles() {
		this.widgetClass = POPUP_CLASS_MAPPING[this.position];
	}

	/**
	 * Reset widget and parent classes
	 */
	resetStyles() {
		this.widgetClass = '';
		this.previewContainerClass = '';
	}

	applyStyles() {
		if (this.widgetModel.style === WIDGET_STYLES.BANNER) {
			this.setBannerStyles();
		} else if (this.widgetModel.style === WIDGET_STYLES.POP_UP) {
			this.setPopupStyles();
		}
	}

	addWidgetStyles(element) {
		this.resetStyles();
		this.applyStyles();
		this.applyColors(element);
	}

	@action
	insertStyles(element) {
		this.addWidgetStyles(element);
	}

	@action
	updateStyles(element) {
		this.addWidgetStyles(element);
	}
}
