import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { later, cancel } from '@ember/runloop';
import { getFreddyLanguages } from 'freshservice/utils/freddy-supported-languages';
import {
	OPTIONS,
	MSG_END_POINT,
	MODEL_ATTRIBUTE_MAP
} from 'freshservice/constants/app-components/freddy/editor-copilot/writing-assistant/freddy-writing-assistant';
import TextareaModifier from 'freshservice/Class/form-fields/textarea-modifier';
import FroalaModifier from 'freshservice/Class/form-fields/froala-modifier';

export default class WritingAssistant extends Component {
	@reads('args.editor') editor;
	@reads('args.language') language;
	@reads('args.onGenerateRefineTextInProgress') onGenerateRefineTextInProgress;
	@reads('args.disabled') disabled;

	@service intl;
	@service fetch;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service('sockets.writing-assistant-freddy-rts') writingAssistantFreddyRts;
	@service('freddy/addon') freddyAddons;

	@tracked options = [];
	@tracked refineTextInProgress = false;
	@tracked editorModifier = null;
	@tracked selectedOption = null;
	@tracked isShowTooltip = true;
	@tracked refineTextError;
	@tracked showBanner;
	@tracked showRetry;

	delayedRtsUnsubscribe = null;
	selectedText = null;

	constructor() {
		super(...arguments);
		this.options = OPTIONS(this.intl);
		this.setEditorModifier();
	}

	get targetLanguage() {
		if (this.args.targetLanguage) {
			return this.args.targetLanguage;
		}
		let supportedLangs = getFreddyLanguages(
			this.currentUser,
			this.currentAccount
		);
		let selectedLang = supportedLangs?.find(
			(lang) => lang.code === this.language?.code
		);
		return (
			(selectedLang && this.language.code) || this.currentUser.language || 'en'
		);
	}

	get tooltipText() {
		return this.intl.t(
			this.disabled
				? 'fs.freddy_editor_copilot.writing_assistant.add_text_to_see_options'
				: 'fs.freddy_editor_copilot.writing_assistant.freddy_writing_assistant'
		);
	}

	get tooltipPosition() {
		return this.args.tooltipPosition ? this.args.tooltipPosition : 'top-start';
	}

	get loaderPosition() {
		return this.args.loaderPosition ? this.args.loaderPosition : '';
	}

	get metricsPayload() {
		// Use provided metricsPayload if available, otherwise derive from model
		if (this.args.metricsPayload) {
			return this.args.metricsPayload;
		}
		const model = this.args.model;
		const modelId = model?.id;
		if (modelId) {
			const modelName = model.constructor.modelName;
			const attributeKey = MODEL_ATTRIBUTE_MAP[modelName];

			// If a valid key exists in the map, return the payload
			if (attributeKey) {
					return { [attributeKey]: modelId };
			}
		}
		return {};
	}

	/**
	 * Makes gen-ai api call to refine the selected text and then unsubscribe the channel from the RTS
	 */
	async generateRefinedText() {
		const apiOptions = {
			text: this.selectedText,
			context: {
				account_domain: this.currentAccount.full_domain,
				channel_name: this.writingAssistantFreddyRts.getChannelName(
					'fs_writing_assistant'
				),
				context_type: 'writing_assistant',
				ti: this.writingAssistantFreddyRts.getTracerIndex(),
				user_id: this.currentUser.userId,
				...(this.metricsPayload)
			},
			target_lang: this.targetLanguage,
			tone: this.selectedOption.tone,
		};

		try {
			await this.fetch.request(this.selectedOption.urlPath, {
				method: 'POST',
				body: apiOptions,
			});
			// Unsubscribe from RTS channel post timeout
			this.delayedRtsUnsubscribe = later(() => {
				this.writingAssistantFreddyRts.unSubscribeFreddyChannel(
					this.generateRefineTextErrorCallback.bind(this),
					'fs_writing_assistant'
				);
			}, 30000);
		} catch {
			this.writingAssistantFreddyRts.unSubscribeFreddyChannel(
				this.generateRefineTextErrorCallback.bind(this),
				'fs_writing_assistant'
			);
		}
	}

	/**
	 * RTS message handler
	 * @param {Object} data
	 */
	onResponseFromRTS(data) {
		let msg = JSON.parse(data.msg);

		cancel(this.delayedRtsUnsubscribe);
		this.fetchAndInsertRefinedTextInEditor(msg.message_id);
	}

	/**
	 * fetches refined text and inserts in the selected area of the text editor
	 * @param {string} messageId
	 */
	async fetchAndInsertRefinedTextInEditor(messageId) {
		const requestUrl = `${MSG_END_POINT}?id=${messageId}`;
		const response = await this.fetch.request(requestUrl);
		this.onWritingAssistantDone();

		if (!response?.message) {
			this.generateRefineTextErrorCallback();
			return;
		}

		try {
			const parsedResponse = JSON.parse(response.message);
			if (parsedResponse.generated_text) {
				this.editorModifier.replaceSelectedContent(
					parsedResponse.generated_text
				);
				this.args.onReplaceCallback?.(parsedResponse);
				this.trackSuggestedResponseAccepted();
			} else {
				const code = parsedResponse.error?.code?.toLowerCase() || 'unknown_error';
				this.generateRefineTextErrorCallback(code);
			}
		} catch {
			this.generateRefineTextErrorCallback();
		}
	}

	refineSelectedText() {
		this.refineTextInProgress = true;
		this.onGenerateRefineTextInProgress?.(true, {
			loadingText: `${this.intl.t(this.selectedOption.loadingText)}...`,
		});
		this.selectedText = this.editorModifier.getSelectedContent();
		this.editorModifier.disableEditor?.();
		this.args.setCopilotInProgress?.(true);
		/*
					Flow:
				1) subscribe to RTS channel
				2) trigger gen ai api call to get refined text
				3) wait for response from RTS, unsubscribe channel
				and add refined text to the editor
		*/

		this.writingAssistantFreddyRts.subscribeFreddyChannel(
			this.generateRefinedText.bind(this), // triggers gen-ai api call post RTS channel subscription
			this.onResponseFromRTS.bind(this), // RTS messge handler method
			'fs_writing_assistant'
		);
	}

	generateRefineTextErrorCallback(errorResponseCode) {
		this.onWritingAssistantDone();

		const selectedTextIsEmpty = !this.selectedText || this.selectedText.trim().length == 0;
		const errorLabel = selectedTextIsEmpty ? 'no_text' : this.selectedOption.errorLabel;

		this.refineTextError = this.intl.lookup(`freddy_ai_common.errors.${errorResponseCode}`)
			?? this.intl.t(`fs.freddy_editor_copilot.writing_assistant.errors.${errorLabel}`);

		this.showRetry = !selectedTextIsEmpty;

		if (this.args.isTinyMceEditor) {
			const flashOptions = { sticky: true };
			if (this.showRetry) {
				flashOptions.link = {
					text: this.intl.t('fs.tickets.conversations.retry'),
					action: () => this.onWritingAssistantSelect(this.selectedOption),
				};
			}
			this.flashMessages.danger(this.refineTextError, flashOptions);
		} else {
			this.showBanner = true;
		}
	}

	onWritingAssistantDone() {
		this.refineTextInProgress = false;
		this.onGenerateRefineTextInProgress?.(false);
		this.editorModifier.enableEditor?.();
		this.args.setCopilotInProgress?.(false);
	}

	trackSuggestedResponseAccepted() {
		// Intent is the tone (professional, casual, friendly) or the action type (expand_text, rephrase_text)
		const intent = this.selectedOption?.tone || this.selectedOption?.errorLabel;
		const payload = {
			...this.metricsPayload,
			feature_name: 'writing_assistant',
			event_type: 'click',
			metric_type: 'suggested_response_accepted',
			intent: intent
		};
		this.freddyAddons.logMetricsApi.perform({ path: '/writing_assistant/click', payload });
	}

	@action
	setEditorModifier() {
		if (this.args.editorModifier) {
			this.editorModifier = this.args.editorModifier;
		} else if (this.editor && !this.editorModifier) {
			this.editorModifier = this.args.isRichText
				? new FroalaModifier(this.editor)
				: new TextareaModifier(this.editor);
		}
	}

	@action
	onWritingAssistantSelect(value) {
		this.selectedOption = value;
		this.refineSelectedText();
	}

	@action
	onWritingAssistanceClose() {
		this.isShowTooltip = true;
	}

	@action
	onWritingAssistantFocus() {
		this.isShowTooltip = false;
		if (!this.args.isRichText) {
			this.editorModifier.highlighSelectedText();
		}
	}

	@action
	setWritingAssistantFieldClassInEditor() {
		this.args.setHasWritingAssistant?.(true);
	}

	@action
	closeBanner() {
		this.showBanner = false;
		this.refineTextError = null;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.editorModifier?.destroy?.();
	}
}
