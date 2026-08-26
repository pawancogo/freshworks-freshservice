import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import {
	TAB_SETTINGS,
	SIDE_BAR,
} from 'freshservice/constants/admin/post-incident-reports/manage';

/**
 * Component for managing the Post Incident Reports (PIR) settings.
 * Handles tab navigation, sidebar configuration, and breadcrumbs.
 */
export default class AdminPostIncidentReportsManageComponent extends Component {
	tabSettings = TAB_SETTINGS;
	sidebar = SIDE_BAR;

	@reads('router.currentRoute.name') currentRouteName;

	@service router;
	@service intl;

	@tracked activeTabIndex = 0;

	constructor() {
		super(...arguments);
		this.activeTabIndex = this.tabSettings.findIndex(
			(tab) => tab.route === this.currentRouteName
		);
	}

	/**
	 * Breadcrumbs for the component, used for navigation and display.
	 * @returns {Array} Array of breadcrumb objects.
	 */
	get breadcrumbs() {
		return [
			{
				title: this.intl.t('fs.post_incident_report.manage.title'),
				testId: this.intl.t('fs.post_incident_report.manage.title'),
			},
		];
	}

	/**
	 * Handles tab change events.
	 * Transitions to the route associated with the selected tab.
	 *
	 * @param {String} tab - The name of the new tab.
	 * @param {String} oldTab - The name of the previous tab.
	 * @param {Event} event - The event object triggered by the tab change.
	 */
	@action
	onTabChange(tab, oldTab, event) {
		if (event) {
			this.router.transitionTo(
				this.tabSettings.find((tabObj) => tabObj.name === tab)?.route
			);
		}
	}
}
