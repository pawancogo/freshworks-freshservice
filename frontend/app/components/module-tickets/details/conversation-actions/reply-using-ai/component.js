import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { REPLY_USING_AI_OPTIONS as OPTIONS } from 'freshservice/constants/app-components/freddy/editor-copilot/more-responses';
import { TRS_SOURCES } from 'freshservice/services/metrics/trs';

export default class ModuleTicketsDetailsConversationActionsReplyUsingAiComponent extends Component {
	@service currentAccount;

	@tracked dropdownRef; // To open/close dropdown programatically, when loading
	optionsNames = OPTIONS;

	/** Input: Callback on click of suggest resolution option */
	onSuggestResolutionSelect = this.args.onSuggestResolutionSelect || (() => {});
	/** Input: Callback on click of any of the other 4 options */
	onOtherOptionSelect = this.args.onOtherOptionSelect || (() => {});

	/** Input: Follow up is disabled if no prior comment by an agent (comes from backend) */
	get isFollowUpAllowed() {
		return this.args.isFollowUpAllowed || false;
	}

	/** Input: Is resolution steps already submitted as part of some previous comment */
	get isResolutionGiven() {
		return this.args.isResolutionGiven || false;
	}

	/** Input: Is resolution unavailable after fetching, as no relevant articles found */
	get isResolutionUnavailable() {
		return this.args.isResolutionUnavailable || false;
	}

	/** Input: Resolution wasn't cached, so fetching from Freddy RTS api */
	get isResolutionFetching() {
		return this.args.isResolutionFetching || false;
	}

	/** Input: Is ticket resolved, closed or completed */
	get isTicketResolved() {
		return this.args.isTicketResolved || false;
	}

	/** Util: Resolution option is disabled */
	get isResolutionOptionDisabled() {
		return (
			this.isResolutionFetching ||
			this.isResolutionGiven ||
			this.isTicketResolved ||
			this.isResolutionUnavailable
		);
	}

	/** Util: Follow up option is disabled */
	get isFollowUpOptionDisabled() {
		return this.isTicketResolved || !this.isFollowUpAllowed;
	}

	/** Which TRS button was clicked (Inner button below the editor, outer button in the conversation bar, or placeholder ghost text) */
	get trsSourceForMetrics() {
		if (this.args.triggerDesign === 'button') {
			return TRS_SOURCES.OUTER_BUTTON;
		} else {
			return TRS_SOURCES.INNER_BUTTON;
		}
	}

	/** Translation: All translation keys for this component, stored elsewhere for readability */
	tKeyBase = 'fs.freddy_editor_copilot.reply_using_ai';
	tKeys = {
		title: `${this.tKeyBase}.title`,
		ghostReplyText: `${this.tKeyBase}.ghost_reply_text`,
		ghostReplyTab: `${this.tKeyBase}.ghost_reply_tab`,
		options: {
			suggestSteps: `${this.tKeyBase}.options.suggest_steps`,
			acknowledge: `${this.tKeyBase}.options.acknowledge`,
			requestInfo: `${this.tKeyBase}.options.request_info`,
			requestConfirmation: `${this.tKeyBase}.options.request_confirmation`,
			followUp: `${this.tKeyBase}.options.follow_up`,
		},
		disabled: {
			isResolutionGiven: `${this.tKeyBase}.options.disabled.suggest_steps_resolution_given`,
			isResolutionFetching: `${this.tKeyBase}.options.disabled.suggest_steps_loading`,
			isResolutionUnavailable: `${this.tKeyBase}.options.disabled.suggest_steps_no_resolution`,
			followUpDisallowed: `${this.tKeyBase}.options.disabled.follow_up_disallowed`,
			disabledAsTicketResolved: `${this.tKeyBase}.options.disabled.disabled_as_ticket_resolved`,
		},
	};

	constructor() {
		super(...arguments);
		document.addEventListener(
			'setReplyUsingAiDropdownState',
			this.setDropDownState
		);
	}

	/** Auto close/open dropdown from parent, for ghost text */
	@action
	setDropDownState(event) {
		if (this.args.triggerDesign === 'bar') {
			if (event.detail.state === 'open') {
				this.dropdownRef.actions.open();
			}
		}
	}

	/** We use dropdownRef to programmatically close the dropdown */
	@action
	storeDropdownRef(dropdownRef) {
		this.dropdownRef = dropdownRef;
	}

	@action
	suggestResolutionSelect() {
		/**
		 * We have this check as we allow click pointer events on the disabled option
		 * With css pointer events restricted, hover won't show tooltips on the disabled option
		 * Hence, we allow css click/hover on disabled, and restrict click callbacks in js below
		 */
		if (this.isResolutionOptionDisabled) {
			return;
		}

		this.onSuggestResolutionSelect();
		this.dropdownRef.actions.close();
	}

	/** On click of any action except "Suggest resolution steps", callback & handle in reply component */
	@action otherOptionSelect(type) {
		if (
			(this.isTicketResolved && type === this.optionsNames.ACKNOWLEDGE) ||
			(this.isTicketResolved && type === this.optionsNames.REQUEST_INFO) ||
			(this.isFollowUpOptionDisabled && type === this.optionsNames.FOLLOW_UP)
		) {
			return;
		}

		this.onOtherOptionSelect(type);
		this.dropdownRef.actions.close();
	}

	/** Log instrumentation & callback to start fetching resolutions from Freddy */
	@action
	onDropdownOpen() {
		this.args.onDropdownOpen?.();
	}

	willDestroy() {
		super.willDestroy();
		document.removeEventListener(
			'setReplyUsingAiDropdownState',
			this.setDropDownState
		);
	}
}
