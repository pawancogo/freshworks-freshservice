import Component from '@glimmer/component';
import {action} from '@ember/object';
import {tracked} from '@glimmer/tracking';
import {inject as service} from '@ember/service';
import {task} from "ember-concurrency";
import { AUTO_TRANSLATE_OPTED_IN, AUTO_TRANSLATE_OPTED_OUT } from 'freshservice/constants/common/freddy-suggestions/suggestions';

const SETTINGS_POPUP = {
	offsetTop: 8
};
export default class FreddyTranslateBadgeSettingsComponent extends Component {
	@service currentUser;
	@service fetch;
	@service currentAccount;
	@service intl;
	@service flashMessages;
	// The below service is used for logging metrics for usage of the auto translate service.
	@service('freddy.addon') freddyAddon;

	@tracked isPopoverOpen = false;
	@tracked disableAutoTranslate = true;

	popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setPopoverPosition(data);
				}
			}
		}
	};

	constructor() {
		super(...arguments);
		this.updateAutoTranslate();
	}

	updateAutoTranslate() {
		// Update Auto Translate from current User Preferences
		this.disableAutoTranslate = this.currentUser?.preferences?.auto_translate_disabled;
	}

	// Embed panel only — positive naming for the new preferences UI.
	get embedAutoTranslateEnabled() {
		return !this.disableAutoTranslate;
	}

	@action
	setAutoTranslate(bool) {
		this.disableAutoTranslate = bool;
	}

	@action
	selectPreference(disableAutoTranslate) {
		if (this.saveUserPreference.isRunning || this.disableAutoTranslate === disableAutoTranslate) {
			return;
		}

		this.disableAutoTranslate = disableAutoTranslate;
		this.saveUserPreference.perform();
	}

	@action
	selectEmbedPreference(autoTranslateEnabled) {
		this.selectPreference(!autoTranslateEnabled);
	}

	@action
	async togglePopover() {
		this.isPopoverOpen ? this.closePopover() : this.openPopover();
	}

	@action
	openPopover() {
		this.isPopoverOpen = true;
	}

	@action
	closePopover() {
		if (!this.isPopoverOpen) {
			return;
		}
		this.isPopoverOpen = false;
	}

	/**
	 * Sets the Settings popup position
	 * @param data
	 */
	@action
	setPopoverPosition(data) {
		const {reference, popper} = data.instance;
		const {height: triggerHeight} = reference.getBoundingClientRect();
		popper.style.top = `${triggerHeight - SETTINGS_POPUP.offsetTop}px`;
	}

	/**
	 * Updates User Preference on Save Click of Auto Translate Settings
	 * @returns None
	 */
	@(task(function* () {
		// Update User Preference
		const url = `agents/${this.currentUser.userId}/preferences`;
		const options = {
			method: 'PUT',
			body: {
				auto_translate_disabled: this.disableAutoTranslate,
			},
		};
		yield this.fetch.request(url, options).then(() => {
			this.flashMessages.success(
				this.intl.t('fs.freddy_translate.popover.toast_message_success')
			);
			this.currentUser.preferences.auto_translate_disabled = this.disableAutoTranslate;
			this.sendAutoTranslateMetrics();
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
		if (!this.args.embedMode) {
			this.closePopover();
		}
	}).drop()) saveUserPreference;

	sendAutoTranslateMetrics() {
		const metricsPayload = {
			module_name: this.args?.metricsPayload?.moduleName || '',
			module_id: this.args?.metricsPayload?.moduleId || '',
			agent_id: this.currentUser.userId,
			auto_translate_disabled: this.disableAutoTranslate,
			feature_name: 'auto_translate',
			metric_type: this.disableAutoTranslate ? AUTO_TRANSLATE_OPTED_OUT : AUTO_TRANSLATE_OPTED_IN
		}
		this.freddyAddon.logMetricsApi.perform({
			path: '/auto_translate/click',
			payload: metricsPayload
		});
	}

	get isDisabledSavebutton() {
		return this.saveUserPreference.isRunning;
	}

}
