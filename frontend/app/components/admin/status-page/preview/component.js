import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { action } from "@ember/object";

import { SERVICE_STATUSES, INCIDENT_SECTION_CONTENT, FONT_LINK } from 'freshservice/constants/admin/status-page/preview';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import { SYSTEM_FONT_STACK_LABEL, SYSTEM_FONT_STACK_VALUE} from 'freshservice/constants/admin/status-page/customization/page-branding';
import { SERVICE_COMPONENTS } from 'freshservice/utils/status-page';
import { getTextColor } from 'freshservice/utils/color-utils';

export default class AdminStatusPagePreviewComponent extends Component {
	componentTypes = COMPONENT_TYPES;
	incident = INCIDENT_SECTION_CONTENT;
	fontId = 'dynamic-web-fonts';

	@service intl;

	@reads('args.model.settings.footers') footerLinks;
	@reads('args.model.settings.headers') headerLinks;
	@reads('args.model.settings.show_title') showTitle;
	@reads('args.model.settings.show_rss') showRss;
	@reads('args.model.settings.copyright_disclaimer') copyright;
	@reads('args.model.settings.top_status_message') topStatusMessage;
	@reads('args.model.name') titleName;
	@reads('args.model.settings.description') description;
	@reads('args.model.settings.seo_meta.title') seoMetaTitle;
	@reads('args.model.logo.canonicalUrl') companyLogoUrl;
	@reads('args.model.favicon.canonicalUrl') faviconUrl;
	@reads('args.model.components') serviceComponents;
	@reads('args.model.settings.brand_identity') brandIdentity;
	@reads('args.model.settings.support') support;
	@reads('args.model.settings.social_links') socialLinks;
	@reads('args.model.settings.home_page_url') homePageUrl;

	constructor() {
		super(...arguments);
		this.serviceStatuses = SERVICE_STATUSES;
		this.addStyles();
	}

	get websiteTitleName() {
		return this.seoMetaTitle ? this.seoMetaTitle : this.titleName;
	}

	get filteredServiceComponents() {
		return this.args.serviceComponents || SERVICE_COMPONENTS.filterServiceComponents(this.serviceComponents);
	}

	get shouldDisplayEmptyMessage() {
		return !this.filteredServiceComponents?.length;
	}

	get topStatusMessageValue() {
		return this.topStatusMessage ? this.topStatusMessage : this.intl.t('fs.status_page.preview.all_services_label', {
			locale : 'en'
		});
	}

	getCssVariableName(key) {
		return `--statuspage-${key.replaceAll('_', '-')}`;
	}

	getCssVariableValue(font) {
		return font === SYSTEM_FONT_STACK_LABEL ? SYSTEM_FONT_STACK_VALUE : font
	}

	addStyles() {
		const head = document.querySelector('head');
		const link  = document.createElement('link');
		link.id = this.fontId;
    link.rel  = 'stylesheet';
    link.type = 'text/css';
    link.href = FONT_LINK;
    link.media = 'all';
    head.appendChild(link);
	}

	applyColors(element) {
		if(this.brandIdentity) {
			Object.keys(this.brandIdentity.serialize())?.forEach((brandIdn) => {
				element.style?.setProperty(this.getCssVariableName(brandIdn), this.getCssVariableValue(this.brandIdentity[brandIdn]));
			});
			element.style?.setProperty('--statuspage-button-color', getTextColor(this.brandIdentity['button_bg_color']));
		}
	}

	@action
	insertStyles(element) {
		this.applyColors(element);
	}

	@action
	updateStyles(element) {
		this.applyColors(element);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		document.querySelector(`#${this.fontId}`)?.remove();
	}
}
