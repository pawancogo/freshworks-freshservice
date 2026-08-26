import Component from '@glimmer/component';

import { inject as service } from "@ember/service";
import { APPLICATION_WIDGET_ICON } from 'freshservice/constants/widgets-sidebar/tickets/common';
import { SUMMARY, REQ_INFO, RESPONDERS, TIME_ENTRY,CHECKLIST,  NATIVE_SIDEBAR_APPS, DEFAULT_WIDGET_ICONS, WIDGET_ID_BY_NAME, INTERNAL_WIDGETS, COLLABORATION, POST_INCIDENT_REPORT, EXPERIENCE_SCORE_CARD, FIREHYDRANT } from 'freshservice/constants/widgets-sidebar/tickets/details';
import {NON_SR_NATIVE_APPS} from 'freshservice/constants/widgets-sidebar/common';

export default class ModuleTicketsDetailsSidebarComponent extends Component {

	@service currentAccount;

	applicationWidgetIcon = APPLICATION_WIDGET_ICON;
	internalWidgets = INTERNAL_WIDGETS;
	defaultSelectedWidget = WIDGET_ID_BY_NAME[SUMMARY];

	module = 'ticket'
	page = 'details'

	get allWidgets() {
		return DEFAULT_WIDGET_ICONS;
	}

	get defaultWidgetIcons() {
		let allWidgets = this.allWidgets;
		if(this.args.isInvalidEntity) {
			allWidgets = allWidgets.filter((widget) => widget.id === REQ_INFO || widget.id === RESPONDERS);
		}
		if(!this.args.canShowResponderWidget) {
			allWidgets = allWidgets.filter((widget) => widget.id !== RESPONDERS);
		}
		if(!this.args.canViewTimeEntries) {
			allWidgets = allWidgets.filter((widget) => widget.id !== TIME_ENTRY);
		}
		if(!this.args.canShowCollabWidget) {
			allWidgets = allWidgets.filter(widget => widget.id !== COLLABORATION)
		}
		if(!this.args.canShowPostIncidentReportWidget) {
			allWidgets = allWidgets.filter(widget => widget.id !== POST_INCIDENT_REPORT)
		}
		if(!this.args.canShowExperienceScoreCardWidget) {
			allWidgets = allWidgets.filter(widget => widget.id !== EXPERIENCE_SCORE_CARD);
		}
		if(!(this.args.model.isServiceRequest && this.currentAccount.hasTempFeature('esm_agent_checklist'))) {
			allWidgets = allWidgets.filter(widget => widget.id !== CHECKLIST)
		}

		if (!this.args.canShowFireHydrantWidget) {
			allWidgets = allWidgets.filter((widget) => widget.id !== FIREHYDRANT);
		}

		return allWidgets;
	}

	get nativeSidebarSupportedApps() {
		let nativeApps = NATIVE_SIDEBAR_APPS;
		if (this.args.isServiceRequest) {
			nativeApps = nativeApps.filter((app) => !NON_SR_NATIVE_APPS.includes(app));
		}
		return nativeApps;
	}
}
