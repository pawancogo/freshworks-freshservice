import Component from '@glimmer/component';

import { next } from '@ember/runloop';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { set, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {
	TRIGGER_TYPES, SURVEY_PLACEHOLDER_URL, EMAIL_EMBED_SURVEY_URL, EMAIL_EMBED_REPLY_TEMPLATE, CHANNEL_TABS, CHANNEL_COMPONENT_PREFIX,
	DELETE_CHANNEL_URL, AGENT_MANUALLY_ADD_SURVEY_OPTION, TRIGGER_EVENT_REPLY_FIELD_TYPES, SUPPORT_PORTAL_ID, EMAIL_EMBED_ID
} from 'freshservice/constants/triggers/form';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
export default class ModuleTriggerFormChannelsComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;
	@service currentAccount;

	@tracked channelTabs = [];
	@tracked activeTabIndex = 0;
	@tracked emailPlaceholders = [];
	@tracked isChannelContentLoading = false;
	@tracked isTriggerSaveInProgress = false;
	@tracked portalChannelPlaceholders = {
		contentPlaceholder: this.intl.t('fs.surveys.portal_content_placeholder_text'),
		buttonTextPlaceholder: this.intl.t('fs.surveys.portal_button_placeholder_text')
	};
	@tracked surveyEmailEmbedContent;
	@tracked emailReplyTemplate;
	@tracked emailReplySubject;

	channelTabsOrder = [];
	hasLoadedChannelsList = [];
	savedScheduleConfigState = {};
	channelComponentPrefix = CHANNEL_COMPONENT_PREFIX;
	workspaceId = this.model.workspaceId || this.currentAccount.currentWorkspaceId;
	editTriggerPage = this.args.editTriggerPage;
	surveyServOrgin = this.currentAccount.csatSurvey.iframe_origin; 

	constructor() {
		super(...arguments);

		this.setChannelConfigData();
		this.fetchChannelDependencies();
	}

	get model() {
		return this.args.model;
	}

	get showEmailEmbedChannel() {
		return this.model.event?.name === TRIGGER_EVENT_REPLY_FIELD_TYPES[0].value || this.model.event?.name === AGENT_MANUALLY_ADD_SURVEY_OPTION;
	}

	get ableToEditCollector() {
		return this.args.triggerEditable ? 'OWNER' : 'VIEWER';
	}
	
	get disableTriggerFinishBtn() {
		if (!this.args.triggerEditable) {
			return true;
		}

		//isChannelContentLoading set to true, when iframe initializes, it set to false when the content loaded used to disable the finish button while content loading
		return this.isChannelContentLoading || !this.canEnableFinishButton;
	}

	get canEnableFinishButton() {
		return this.showEmailEmbedChannel || (this.listOfChannelsSelected.length > 0 && this.isPortalPlaceholdersValid);
	}

	get listOfChannelsSelected() {
		return this.channelTabs.filter(tab => tab.tabSelected);
	}

	get isPortalPlaceholdersValid() {
		const portalChannelSelected = this.listOfChannelsSelected.find(tab => tab.channelId === SUPPORT_PORTAL_ID);
		return portalChannelSelected ? (this.portalChannelPlaceholders.contentPlaceholder.length && this.portalChannelPlaceholders.buttonTextPlaceholder.length) : true;
	}

	get isEmailPlaceholderFetched() {
		return !this.fetchEmailPlaceholders.isRunning;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get filteredChannelTabs() {
		return CHANNEL_TABS(this.currentAccount,  this.args.triggerEditable).filter(tab => tab.visible);
	}

	/**
	 * Filters and sets visible channel tabs based on installed apps, roles and trigger type
	 * - Filters tabs by visibility status from CHANNEL_TABS configuration
	 * - For scheduled triggers, excludes support portal channel from available options
 	*/
	setVisibleChannelTabs() {
		this.channelTabs = this.filteredChannelTabs;

		if(TRIGGER_TYPES['scheduled'] === this.model.triggerType) { 
			this.channelTabs = this.channelTabs.filter(tab => tab.channelId !== SUPPORT_PORTAL_ID);
		}
	}

	/**
	 * Sets Email as the default channel
	 * because email collector is prioritized to appear first in the list
	 */
	setDefaultSelectedChannels() {
		this.channelTabs[0].tabSelected = true;
		this.channelTabs = [...this.channelTabs];
	}

	/**
	 * Configures and initializes channel data for the survey trigger
	 * - Marks selected channels and configures portal placeholders if present
	 * - Handles default channel selection when no channels are configured
	 * - Resets to default channels when manual trigger is changed to auto trigger
	 * - Sets up channel tab order and active tab index for UI rendering
 	*/
	setChannelConfigData() {
		this.setVisibleChannelTabs();

		if (isPresent(this.model.channels)) {
			this.model.channels.forEach(channel => {
				let channelTab = this.channelTabs.find(tab => tab.channelId === channel.type);
				if (channelTab) {
					channelTab.tabSelected = true;

					if (channelTab.channelId === SUPPORT_PORTAL_ID) {
						this.portalChannelPlaceholders = {
							contentPlaceholder: channel.portal_content,
							buttonTextPlaceholder: channel.button_placeholder_content
						}
					}
				}
			});

			this.channelTabs = [...this.channelTabs];
		} else {
			this.setDefaultSelectedChannels();
		}

		// In Edit Scenario Manual trigger resetted to auto trigger
		if(this.editTriggerPage && !this.showEmailEmbedChannel) {
			const oldEvent = this.model.changedAttributes().event?.[0];

			if(oldEvent?.name === TRIGGER_EVENT_REPLY_FIELD_TYPES[0].value || oldEvent?.name === AGENT_MANUALLY_ADD_SURVEY_OPTION) {
				this.setDefaultSelectedChannels();
			}
		}
		
		//channelTabsOrder array used to focus the first tab if the multiple tabs are selected & also used to sort channels array which is sent to BE
		this.channelTabsOrder = this.channelTabs.map(tab => tab.channelId);
		this.activeTabIndex = isPresent(this.model.channels) ? this.channelTabsOrder.indexOf(this.model.channels[0].type) : 0;
	}

	/**
	 * Validates and processes channels that need to be deleted
	 * 
	 * This function handles two scenarios:
	 * 1. When a new survey is updated:
	 *    - Collects all existing collector IDs for deletion
	 * 
	 * 2. When updating existing channels:
	 *    - Compares previous and current channel lists
	 *    - Marks removed channels as deleted
 */
	validateChannelsToDelete() {
		const triggerChanges = this.model.changedAttributes();
		let existingChannelList = triggerChanges.channels?.[0] || [];
		this.triggerSurveyIdUpdated = isPresent(triggerChanges.surveyId);

		 //if new survey is associated, will get the old collector list & call delete channel api.
		if (this.triggerSurveyIdUpdated) {
			this.toBeDeletedCollectorIds = existingChannelList.map(item => item.id);
			this.existingSurveyId = triggerChanges.surveyId?.[0];
		} else {
			// compare model previous & updated states to find out which channels are deleted.
			let updatedChannelList = this.model.channels;
			
			let finalChannelList = existingChannelList.map(channel => {
				let updatedChannel = updatedChannelList.find(item => item.id === channel.id);

				if (!updatedChannel) {
					return { ...channel, deleted: true };
				}

				return updatedChannel;
			});
	
			//if any new channels added 
			updatedChannelList?.forEach(channel => {
				if (!finalChannelList.find(item => channel.id === item.id)) {
					finalChannelList.push(channel);
				}
			});
	
			this.model.channels = finalChannelList;
		}
	}


	/**
	 * Handles form submission for trigger configuration
	 * 
	 * 1. Manages email embed channel configuration separately
	 * 2. Handles iframe loading states and channel updates:
	 *    - Filters out unloaded iframe channels in edit mode
	 *    - Maintains existing channel data for unloaded iframes
	 *    - Updates loaded iframes data accordingly
	 * 4. Processes channel updates by:
	 *    - Handling support portal configuration separately
	 *    - Sending postMessage events to loaded iframes
	 */
	@action
	onTriggerFormSubmit() {
		this.isTriggerSaveInProgress = true;
		this.isChannelContentLoading = true;

		//EMAIL_EMBED CASE
		if(this.showEmailEmbedChannel) {
			this.updateEmailEmbedConfig();
			return;
		}

		
		const channelsToUpdate = this.editTriggerPage ?
			this.listOfChannelsSelected.filter(channel => this.hasLoadedChannelsList.includes(channel.id))
			: this.listOfChannelsSelected;

		/**
		 * We cannot trigger the save event for an iframe that hasn't loaded. Therefore, we gather information about the channels that are loaded 
		 * and emit events based on them, while retaining the existing entries from the old model object for the not loaded channels.
		**/
		if (this.editTriggerPage && this.model.channels) {
			this.model.channels = this.model.channels.filter(
				currentChannel => {
					const isNotInUpdateList = !channelsToUpdate.some(updateChannel => updateChannel.channelId === currentChannel.type); //updated list
					const isInSelectedList = this.listOfChannelsSelected.some(selectedChannel => selectedChannel.channelId === currentChannel.type); //selected list
					return isInSelectedList && isNotInUpdateList;
				}
			);
		} else {
			this.model.channels = [];
		}

		// Post message events to form save on survey serv side
		if(channelsToUpdate.length) {
			channelsToUpdate.forEach(channel => {
				if (channel.channelId === SUPPORT_PORTAL_ID) {
					const triggerChanges = this.model.changedAttributes();

					// if surveyId updated, create new portal collector
					const portalCollector = this.editTriggerPage
						? (isPresent(triggerChanges.surveyId) ? undefined : triggerChanges.channels?.[0].find(ch => ch.type === SUPPORT_PORTAL_ID))
						: undefined;

					this.updateTriggerCollector({
						detail: {
							formValues: {
								id: portalCollector?.id,
								channel: SUPPORT_PORTAL_ID,
								portal_content: this.portalChannelPlaceholders.contentPlaceholder,
								button_placeholder_content: this.portalChannelPlaceholders.buttonTextPlaceholder
							}
						}
					});
				} else {
					const iframeWindow = document.querySelector(`#${channel.id} #survey-serv-iframe`).contentWindow;

					iframeWindow.postMessage({
						name: channel.formSaveEventId
					}, this.surveyServOrgin);
				}
			});
		} else {
			this.updateTriggerCollector();
		}
			
	}

	/**
	 	* Updates trigger collector configuration and manages channel updates
		* 1. Adds new channel data to model if provided:
		*    - Includes channel ID, type, and portal-specific content
		*    - Maintains existing channels while adding new ones
		* 
		* 2. Manages the update process:
		*    - Waits for all channel updates before proceeding
		*    - Validates and processes channel deletions in edit mode
		*    - Sorts channels according to predefined tab order for UI consistency
		*    - Triggers final model save
 */
	@action
	updateTriggerCollector(data) {
		if(data) {
			this.model.channels = [
				...this.model.channels,
				{
					id: data.detail?.formValues.id,
					type: data.detail?.formValues.channel,
					portal_content: data.detail?.formValues.portal_content,
					button_placeholder_content: data.detail?.formValues.button_placeholder_content
				}
			]
		}

		// wait for all channel messages to proceed the trigger save
		if (this.model.channels.length !== this.listOfChannelsSelected.length) { return; }

		if (this.editTriggerPage) {
			this.validateChannelsToDelete();
		}

		//sort the channels to maintain the order to show the icons in trigger list view
		this.model.channels.sort((a, b) => this.channelTabsOrder.indexOf(a.type) - this.channelTabsOrder.indexOf(b.type));

		this.saveTriggerModel();
	}

	@action
	updateEmailEmbedConfig() {
		const emailEmbedCollector = this.editTriggerPage
		? this.model.channels?.find?.(ch => ch.type === EMAIL_EMBED_ID)
		: undefined;

		this.model.channels = [{
			id: emailEmbedCollector?.id,
			type: EMAIL_EMBED_ID,
		}];

		if (this.editTriggerPage) {
			this.validateChannelsToDelete();
		}

		this.saveTriggerModel();
	}

	@action
	updateChannelLoadingState(state) {
		this.isChannelContentLoading = state;
	}

	@action
	handleCollectorFormChange(state, data) {
		this.updateChannelLoadingState(state);

		//if validation fails, hide the loader. SS will send isValid as 'false' when validation fails
		if (!data?.detail?.isValid) {
			this.isTriggerSaveInProgress = false;
		}
	}

	/**
	 * Adds a channel to the list of loaded channels
 	*/
	@action
	updateLoadedChannelsList(channel) {
		this.hasLoadedChannelsList.push(channel);
	}

	/**
 	* Resets channel configuration to its initial state
	* 
	* - Clears existing channel tabs
	* - Resets active tab index to 0
	* - Initializes portal channel placeholders with default text
	*/
	@action
	resetChannelConfiguration() {
		if (!this.showEmailEmbedChannel) {
			this.channelTabs = [];
			this.activeTabIndex = 0;
			this.isChannelContentLoading = true;
			this.portalChannelPlaceholders = {
				contentPlaceholder: this.intl.t('fs.surveys.portal_content_placeholder_text'),
				buttonTextPlaceholder: this.intl.t('fs.surveys.portal_button_placeholder_text')
			};
			
			next(() => {
				// to retrigger the tabs component we nullify the channelTabs array to [], then setting it in next loop 
				this.setVisibleChannelTabs();
				this.setDefaultSelectedChannels();
				this.channelTabsOrder = this.channelTabs.map(tab => tab.channelId);
			});
		}
	}

	@action
	resetTriggerTypeRelatedConfig() {
		this.emailPlaceholders = []; //for type change, clear the placeholders array, to refetch it again
		this.resetChannelConfiguration();
		this.fetchChannelDependencies();
	}

	@action
	resetSurveyRelatedConfig() {
		this.surveyEmailEmbedContent = null; //clear old survey question content, fetch it again if user assocaite the new survey.
		this.resetChannelConfiguration();
		this.fetchChannelDependencies();
	}

	@action
	resetEventRelatedConfig() {
		this.fetchChannelDependencies();

		// User switches from manual trigger to automatic.
		const prevEventState = this.model.changedAttributes().event?.[0];
		if(prevEventState && (prevEventState.name === TRIGGER_EVENT_REPLY_FIELD_TYPES[0].value || prevEventState.name === AGENT_MANUALLY_ADD_SURVEY_OPTION )) {
			this.resetChannelConfiguration();
		}
	}

	@action
	fetchChannelDependencies() {
		if (this.showEmailEmbedChannel) {
			const isTemplateFetched = isPresent(this.emailReplyTemplate) && isPresent(this.emailReplySubject); 
			const isEmailEmbedContentFetched = isPresent(this.surveyEmailEmbedContent);
			if (!isTemplateFetched) {
				this.fetchEmailTemplate.perform();
			}

			if(!isEmailEmbedContentFetched && this.model.surveyId) {
				this.fetchSurveyEmailEmbedContent.perform();
			}

		} else {
			if (!this.emailPlaceholders?.length) {
				this.fetchEmailPlaceholders.perform();
			}
		}
	}

	@action
	clearInvalidScheduleMonthConfig() {
		// The backend only accepts user-selected values, so we remove the other values before making the save call. 
		// Therefore, we store the current state in a variable before deleting. If any errors occur, we can revert to this saved state.

		this.savedScheduleConfigState = {
			week_occurrence: this.model.schedule.week_occurrence,
			day_list: this.model.schedule.day_list,
			month_occurrence: this.model.schedule.month_occurrence,
			monthOccurenceSelected: this.model.monthOccurenceSelected
		};   

		if (this.model.schedule.month_occurrence && this.model.schedule.week_occurrence) {
			if (this.model.monthOccurenceSelected) {
				set(this.model.schedule, 'week_occurrence', undefined);
				set(this.model.schedule, 'day_list', undefined);
			} else {
				set(this.model.schedule, 'month_occurrence', undefined);
			}
		}
	}

	@action
	resetScheduleMonthConfig() {
		set(this.model.schedule, 'week_occurrence', this.savedScheduleConfigState.week_occurrence);
		set(this.model.schedule, 'day_list', this.savedScheduleConfigState.day_list);
		set(this.model.schedule, 'month_occurrence', this.savedScheduleConfigState.month_occurrence);
		set(this.model, 'monthOccurenceSelected', this.savedScheduleConfigState.monthOccurenceSelected);
	}

/**
 * Updates the selected state of channel tabs when a user clicks on a tab
 * Sets tabSelected: true for the clicked tab in the channelTabs array
 */
	@action
	channelTabSelectUpdate(itemId, property, value) {
		// update the channelTabs array based on user selection.
		const index = this.channelTabs.findIndex(item => item.id === itemId);
		if (index !== -1) {
			let updatedTabs = [...this.channelTabs];
			if (updatedTabs[index] && updatedTabs[index].tabEditable) {
				updatedTabs[index] = { ...updatedTabs[index], [property]: value };
			}
			this.channelTabs = updatedTabs;
		}
	}

	@action
	updatePortalChannelPlaceholders(property, value) {
		this.portalChannelPlaceholders = { ...this.portalChannelPlaceholders, [property]: value };
	}

	@(task(function* () {
		try {
			let PLACEHOLDER_URL = this.intl.formatMessage(SURVEY_PLACEHOLDER_URL, { ws_id: this.workspaceId });
			if(TRIGGER_TYPES['scheduled'] === this.model.triggerType) {
				PLACEHOLDER_URL = `${PLACEHOLDER_URL}?filter=scheduled`
			}

			let results = yield this.fetch.request(PLACEHOLDER_URL);
			this.emailPlaceholders = results.placeholders;
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchEmailPlaceholders;

	@(task(function* () {
		try {
			let emailEmbedUrl = this.intl.formatMessage(EMAIL_EMBED_SURVEY_URL, { ws_id: this.workspaceId, survey_id: this.model.surveyId });
			let resp = yield this.fetch.request(emailEmbedUrl);
			
			this.surveyEmailEmbedContent = resp.email_embed_code;
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchSurveyEmailEmbedContent;

	@(task(function* () {
		try {
			const wsId = this.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID ? PRIMARY_WORKSPACE_DISPLAY_ID : this.workspaceId;
			let replyTemplateUrl = this.intl.formatMessage(EMAIL_EMBED_REPLY_TEMPLATE, { ws_id: wsId });

			let result = yield this.fetch.request(replyTemplateUrl);
			this.emailReplySubject = result.email_template.subject;			
			this.emailReplyTemplate = result.email_template.body;
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchEmailTemplate;

	async saveTriggerModel() {
		this.model.schedule && this.clearInvalidScheduleMonthConfig();
		
		await this.model.save({
			adapterOptions: { workspaceId: this.workspaceId }
		}).then(() => {
			let successMsg = this.args.editTriggerPage ? 'fs.surveys.update_success_msg' : 'fs.surveys.create_trigger_success_msg'
			this.flashMessages.success(this.intl.t(successMsg, { trigger_name: this.model.name }), { htmlSafe: true });
			this.args.onModelClose?.();
			this.args.refreshListView?.();
			if (this.editTriggerPage && this.triggerSurveyIdUpdated) {
				this.deleteChannels();
			}
		}).catch((error) => {
			this.model.schedule && this.resetScheduleMonthConfig();

			this.flashMessages.clearMessages();
			let errMsg, errorCode = error?.errors?.[0]?.code || error?.errors?.[0]?.detail.code;

			if (errorCode === 'duplicate_value') {
				errMsg = this.intl.t('fs.surveys.errors.duplicate_value');
			} else if (errorCode === 'survey_trigger_limit_exceeded') {
				errMsg = this.intl.t('fs.surveys.survey_limit_reached');
			} else {
				errMsg = this.intl.t('fs.errors.something_went_wrong');
			}

			this.flashMessages.danger(errMsg);
			this.isChannelContentLoading = false;
			this.isTriggerSaveInProgress = false;
		});
	}

	async deleteChannels() {
		let deleteChannelUrl = this.intl.formatMessage(DELETE_CHANNEL_URL, { ws_id: this.workspaceId });

		await this.fetch.request(deleteChannelUrl, {
			method: 'PATCH',
			body : {
				trigger_id: this.model.id,
				channel_ids: this.toBeDeletedCollectorIds,
				survey_id: this.existingSurveyId
			}
		});
	}
}
