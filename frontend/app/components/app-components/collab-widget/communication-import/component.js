import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { NOTE_TYPES } from 'freshservice/constants/tickets/conversation';
import translatePaths from 'freshservice/utils/translate-path-value';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { APP_LIST } from 'freshservice/constants/collaboration';
import { reads } from 'macro-decorators';
import { parseRichTextToText } from 'freshservice/utils/common';
import { pluralize } from 'ember-inflector';

class CommunicationImportModel {
	@tracked noteMessage = '';
	@tracked private = true;
	@tracked notifyEmails = [];
}
/**
 * This component is responsible for importing communication transcripts.
 * It allows users to add notes to a communication, select note types,
 * and manage the visibility of the note (private/public).
 * It also handles the loading state and displays success or error messages based on the outcome of the import operation.
 */
export default class CommunicationImport extends Component {
	@service intl;
	@service flashMessages;
	@service commonCollaboration;

	@reads('args.source') source;
	@reads('args.communication') communication;

	@tracked noteModel = new CommunicationImportModel();
	@tracked selectedNoteType = NOTE_TYPES[0];
	communicationImportDetails = {};
	noteTypes = NOTE_TYPES;

	constructor() {
		super(...arguments);
		// Initialize the selected note type and app details when the component is created
		translatePaths(NOTE_TYPES, this.intl);
		this.setCommunicationImportDetails();
	}

	/**
	 * Fetches the app details from APP_LIST based on the appKey passed as an argument.
	 * Sets the communicationImportDetails property with the fetched details or an empty object if not found.
	 * Finds the app details from APP_LIST using the appKey argument and sets the communicationImportDetails property.
	 */
	setCommunicationImportDetails() {
		const app = APP_LIST.find((app) => app.key === this.args.appKey);
		this.communicationImportDetails = app?.communicationImportDetails || {};
	}

	/**
	 * Returns the field options for the Froala editor, including rich text support,
	 * default toolbar options, and a placeholder text based on the app details or a default translation key.
	 */
	get noteFieldOptions() {
		return {
			richText: true,
			...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
			placeholderText: '',
		};
	}

	/**
	 * Updates a property of the noteModel.
	 * @param {string} key - The key to update in the noteModel.
	 * @param {any} value - The value to set for the given key.
	 * If the key is 'noteMessage', it extracts the string from the value object.
	 */
	@action
	onNoteModelChange(key, value) {
		this.noteModel[key] = value;
	}

	/**
	 * Handles changes to the note message field.
	 * Updates the noteModel's noteMessage property with the safe string value.
	 * @param {*} _ Unused argument (commonly the field object or event).
	 * @param {string} fieldName - The name of the field being changed.
	 * @param {string} safeString - The sanitized string value for the note message.
	 */
	@action
	onNoteMessageChange(_, fieldName, safeString) {
		this.onNoteModelChange(fieldName, safeString?.string);
	}

	/**
	 * Updates the selected note type and sets the private property of the noteModel
	 * based on whether the selected note type is private.
	 * @param {object} noteType - The selected note type object.
	 */
	@action
	onNoteTypeChange(noteType) {
		this.selectedNoteType = noteType;
		this.noteModel.private = this.selectedNoteType.id === 'private';
	}

	/**
	 * Handles the success response after adding a note.
	 * Closes the import transcript model, shows a success flash message,
	 * @param {*} responseData
	 */
	handleSuccess(responseData) {
		this.args.closeImportCommunicationModal();
		this.flashMessages.success(
			this.intl.t('fs.tickets.conversations.note_success_msg')
		);
		this.args.onImport(responseData);
	}

	/**
	 * Logs the current state of the noteModel to the console when the "Add Note" action is triggered.
	 * Intended for debugging purposes.
	 */
	@action
	addNote() {
		const sourceId = this.source?.id;
		const sourceType = pluralize(this.source?.constructor.modelName);
		const requestPayload = {
			body: this.noteModel.noteMessage,
			note_text: parseRichTextToText(this.noteModel.noteMessage),
			note_action_type: 'COMMUNICATION_NOTE',
			notify_emails: this.noteModel.notifyEmails,
			private: this.noteModel.private,
			communication: {
				id: this.communication?.id,
				channel_title: this.communication?.zoomMeetingInfo?.meetingId,
				context_id: sourceId,
				context: sourceType,
				channel: this.args.appKey,
			},
			tool: this.args.appKey,
		};
		this.commonCollaboration
			.importCommunicationAsNote(requestPayload)
			.then((responseData) => this.handleSuccess(responseData))
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t(
						'fs.communications.zoom.errors.communication_add_note_failed'
					)
				);
			});
	}
}
