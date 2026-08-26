import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { NOTE_TYPES } from 'freshservice/constants/tickets/conversation';
import translatePaths from 'freshservice/utils/translate-path-value';
import { later, cancel } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { singularize } from 'ember-inflector';
import { getEnvValue } from 'freshservice/utils/common';

class ImportThreadModel {
	@tracked noteContent = '';
	@tracked private = true;
	@tracked notifyEmails = [];
}

class ImportSummaryModel {
	@tracked noteContent = '';
	@tracked private = true;
	@tracked notifyEmails = [];
	@tracked addToChannel = false;
}

const COLLAB_SUMMARY_TIMEOUT = getEnvValue({ prod: 30000, test: 500 });
export default class ImportForm extends Component {
	@service currentUser;
	@service intl;
	@service flashMessages;
	@service commonCollaboration;
	@service('sockets.ticket-details-freddy-rts') freddyRts;
	@service store;

	@tracked noteModel = this.args.showImportThreadForm ? new ImportThreadModel() : new ImportSummaryModel();
	@tracked selectedNoteType;
	@tracked toFieldOptions = [];
	@tracked generateSummaryInProgress;

	constructor() {
		super(...arguments);
		// Set private note as default value
		this.selectedNoteType = this.noteTypes[0];
		translatePaths(NOTE_TYPES, this.intl);
		if(this.args.showImportSummaryForm) this.fetchSummary();
	}

	get noteFieldOptions() {
    return {
      richText: true,
      ...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
			placeholderText: this.intl.t('fs.tickets.add_note'),
      renderInPlace: true
    }
  }

	get contextObj() {
		return this.store.peekRecord(singularize(this.args.context), this.args.contextId);
	}

	get hasReplyPermission() {
		return this.currentUser.hasScopedAbilities(['reply_ticket'], this.contextObj);
	}

	get isSharedWithoutModuleAccess() {
		return this.contextObj && this.contextObj.isSharedWithoutModuleAccess;
	}

	get addNoteDisabled() {
		return this.args.showImportSummaryForm && (this.generateSummaryInProgress || !this.noteModel.noteContent)
	}

	get noteTypes() {
		let isPublicNoteAllowed = !this.args.restrictBusinessAgentAccess &&  (this.isSharedWithoutModuleAccess || this.hasReplyPermission)
		return isPublicNoteAllowed ? NOTE_TYPES : NOTE_TYPES.filter(type => type.id !== 'public');
	}

	extractTextFromHtml(htmlString) {
		let tempElement = document.createElement('div');
		tempElement.innerHTML = htmlString;
		let extractedText = tempElement.textContent || tempElement.innerText;
		return extractedText;
	}

	@action
	onInputChange(key, value) {
		this.noteModel[key] = value;
	}

	@action
	onNoteChange(value) {
		this.noteModel.noteContent = value?.string;
	}

	@action
	onNoteTypeChange(noteType) {
		this.selectedNoteType = noteType;
		this.noteModel.private = this.selectedNoteType === 'private';
	}

	@action
	markAddToChannel(event) {
		this.noteModel.addToChannel = event.target.checked
	}

	@action
	onBack() {
		this.args.onBack();
	}

	@action
	onRegenerateSummary() {
		this.fetchSummary(true)
	}

	@action
	addNote() {
		this.args.showLoader(true);
		let request = {
			body: this.noteModel.noteContent,
			notify_emails: this.noteModel.notifyEmails,
			private: this.noteModel.private,
			conversation_from_summary: false,
			post_to_collab_thread: this.noteModel.addToChannel,
			conversation_thread_info: {
				group_id: this.args.thread.groupId,
				thread_id: parseInt(this.args.thread.id),
				thread_url: this.args.thread.realmThreadUrl,
				channel_name: this.args.thread.realmChannelName,
				context_id: parseInt(this.args.contextId),
				context: this.args.context,
				tool: this.args.appDetails.key,
				note_action_type: this.args.showImportThreadForm ? 'CONVERSATION_NOTE' : 'SUMMARY_NOTE',
				summary_text: this.extractTextFromHtml(this.noteModel.noteContent)
			}
		}
		this.commonCollaboration.addThreadAsNote(request).then((responseData) => {
			this.args.closeModal();
			this.flashMessages.success(this.intl.t('fs.tickets.conversations.note_success_msg'));
			this.store.pushPayload({'conversation': responseData.conversation});
			let recentConversation = this.store.peekRecord('conversation', responseData.conversation.id);
			this.args.updateConversationList(recentConversation);
		}).catch((err) => {
			this.flashMessages.danger(err);
		}).finally(() => {
			this.args.showLoader(false);
		})
	}

	fetchSummary(regenerateSummary = false) {
		this.generateSummaryInProgress = true;
		this.regenerateSummary = regenerateSummary;

		/*
				Flow:
				1) subscribe to RTS channel
				2) trigger generate-ticket-summary api call
				3) wait for summary from RTS, unsubscribe channel
				4) and add summary to summary editor
		*/
		this.freddyRts.subscribeFreddyChannel(
				this.generateSummary.bind(this), // triggers generate summary call post RTS channel subscription
				this.receiveResponseFromRTS.bind(this), // RTS messge handler method
				'contextualCollaborationSummary'
		);
	}

	unsubscribe() {
		this.freddyRts.unSubscribeFreddyChannel(
			this.generateSummaryErrorCallback.bind(this),
			'contextualCollaborationSummary'
		);
	}

	@action
	generateSummary() {
		let params = {
			threadId: this.args.thread.id,
			tool: this.args.appDetails.key,
			contextId: this.args.contextId,
			context: this.args.context,
			groupId: this.args.thread.groupId
		}

		this.commonCollaboration.generateThreadSummary(params).then(() => {
			// Unsubscribe from RTS channel post timeout
			this.delayedRtsUnsubscribe = later(() => {
				this.unsubscribe()
			}, COLLAB_SUMMARY_TIMEOUT);
		})
		.catch(() => {
			this.unsubscribe()
		});
	}

	@action
	receiveResponseFromRTS(data) {
		let msg = JSON.parse(data.msg);
		if (msg.thread_id == this.args.thread.id && msg.tool === this.args.appDetails.key) {
			cancel(this.delayedRtsUnsubscribe);
			this.freddyRts.unSubscribeFreddyChannel(() => {}, 'contextualCollaborationSummary')
			this.generateSummaryInProgress = false;
			this.noteModel.noteContent = msg.generated_text;
		}

		msg.errors && this.generateSummaryErrorCallback(msg.errors.code?.toLowerCase());
	}

	generateSummaryErrorCallback(errorCode) {
		const errorMessage = this.intl.lookup(`freddy_ai_common.errors.${errorCode}`) ?? this.intl.t('fs.tickets.details.summary_error');

		this.generateSummaryInProgress = false;
		this.flashMessages.danger(errorMessage);
	}
}
