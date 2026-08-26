import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { capitalize } from '@ember/string';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { FORM_TABS, FORM_COMPONENT_PREFIX, TAB_INDEX_MAP, ERROR_TABS_INIT } from 'freshservice/constants/dashboard/announcement-widget';
import { inject as service } from '@ember/service';

export default class AnnouncementComponent extends Component {
	@service moment;

	@tracked activeTabIndex = 0;
	@tracked tabErrorStatus = deepCloneNestedObject(ERROR_TABS_INIT);
	@tracked lastCompleteTabIndex;

	formTabs = FORM_TABS;
	componentPrefix = FORM_COMPONENT_PREFIX;
	isNewAnnouncement = this.model.isNew;

	get model(){
		return this.args.model;
	}

	get isFirstTabActive() {
		return this.activeTabIndex === 0;
	}

	get validations() {
		return this.model.validations;
	}

	get isBasicsInputsValid() {
		return this.validations.attrs.workspaceId.isValid && this.validations.attrs.title.isValid && this.validations.attrs.bodyHtml.isValid;
	}

	get isScheduleInputsValid() {
		return this.validations.attrs.visibleFrom.isValid && this.validations.attrs.visibleTill.isValid;
	}

	get isAudienceInputsValid() {
		return this.validations.attrs.agentGroupIds.isValid;
	}

	get isChannelInputsValid() {
		// TODO: check if slack authorization validation needs to be added
		return this.validations.attrs.additionalEmails.isValid && this.validations.attrs.additionalConfig.slack?.channel_ids?.isValid;
	}

	get basicsPaneItemClass() {
		return this.getPaneItemClass('basics');
	}

	get schedulePaneItemClass() {
		return this.getPaneItemClass('schedule');
	}

	get audiencePaneItemClass() {
		return this.getPaneItemClass('audience');
	}

	get channelPaneItemClass() {
		return this.getPaneItemClass('channel');
	}

	getPaneItemClass(tabName){
		let tabIndex = TAB_INDEX_MAP[tabName];

		if(this.tabErrorStatus[tabName]) return 'error';

		if (this.isNewAnnouncement && (this.lastCompleteTabIndex == null || this.lastCompleteTabIndex < tabIndex)) {
			return '';
		}

		return this[`is${capitalize(tabName)}InputsValid`] ? 'filled' : 'error';
	}

	@action
	disableTab(index){
		let hasLastCompleteTab = this.lastCompleteTabIndex || this.lastCompleteTabIndex===0;
		if(this.isNewAnnouncement){
			if (hasLastCompleteTab) {
				return index > this.lastCompleteTabIndex+1 && index > this.activeTabIndex;
			}

			return true;
		}
		return false;
	}

	@action
	goToPreviousTab() {
		this.activeTabIndex -= 1;
	}

	@action
	goToNextTab() {
		if (this.isNewAnnouncement && (this.lastCompleteTabIndex == null || this.lastCompleteTabIndex < this.activeTabIndex)) {
			this.lastCompleteTabIndex = this.activeTabIndex;
		}

		this.activeTabIndex += 1;
	}

	/**
	 * This method udpate a tab's error status.
	 * Called when proceed is clicked on each tab
	 */
	@action
	updateSingleTabError(tabName, hasError){
		this.tabErrorStatus[tabName] = hasError;
		this.updateErrorTabs(this.tabErrorStatus);
	}

	/**
	 * This method used to update tab's error status for multiple tabs.
	 * Called when publish is clicked on the channel's tab, when validations are failed in multiple pages
	 */
	@action
	updateErrorTabs(tabs){
		this.tabErrorStatus = tabs;
	}

	@action
	updateActiveTab(tabIndex){
		this.activeTabIndex = tabIndex;
	}

	@action
	updateCurrentDateTime(){
		set(this.model, 'currentDateTime', this.moment.moment());
	}
}
