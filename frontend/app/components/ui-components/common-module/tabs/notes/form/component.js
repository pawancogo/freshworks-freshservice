import Component from '@glimmer/component';

import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { capitalize } from '@ember/string';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { sendEvent } from '@ember/object/events';
import { inject as service } from '@ember/service';
import fieldsBuilder from 'freshservice/utils/fields-builder';

import { NOTE_TYPES, NOTE_FORM_SCHEMA, NOTE_FORM_FROALA_ID } from 'freshservice/constants/common/details/tabs/note';
import { UPDATE_VALIDATIONS as updateValidations } from 'freshservice/constants/common/details/tabs/note';

export default class UiComponentsCommonModuleTabsNotesFormComponent extends Component {
	@service intl;
	@service store;
	@service flashMessages;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
	@service currentAccount;

	@tracked cloudAttachments = A([]);
	@tracked cloudFiles = this.model.cloudFiles.toArray();
	@tracked attachments = this.model.attachments.length ? this.model.attachments.toArray() : A([]);
	@tracked selectedNoteType = this.isAddNoteModal ? 'private' : this.model.private ? 'private' : 'public';

	//TODO: Permission manager
	isAddNoteModal = this.args.actionType === 'new';
	isChangeModule = this.args.config.module === 'change';

	// Add note check reason - edit or create access is required to allow agent for adding public notes in a change,
	// agent with change view access can add private note alone.
	isRFCEnabled = this.isChangeModule && this.currentAccount.hasFeature('request_for_change') && (this.args.permissions.notes.create || this.args.permissions.notes.edit);
	noteTypes = NOTE_TYPES(this.intl);

	constructor() {
		super(...arguments);
		// reset cloudFiles to prevent send duplicates before each edit
		this.model.set('cloudAttachments', A([]));
		this.isRFCEnabled && this.isAddNoteModal && this.model.set('private', true);
		updateValidations(this.model, { ...this.parentModelConfig });
	}

	get modalTitle() {
		return this.model.isNew ? this.intl.t('fs.common.modules.notes.add_note') : this.intl.t('fs.common.modules.notes.edit_note');
	}

	get submitButtonTitle() {
		return this.model.isNew ? this.intl.t('fs.form.button.save') : this.intl.t('fs.form.button.update');	
	}

	get model() {
		return this.args.model;
	}

	get noteType() {
		return this.noteTypes.find(({ id }) => id === this.selectedNoteType);
	}

	get parentModelConfig() {
		return { 
			moduleName: this.args.parentModel.constructor.modelName, 
			id: this.args.parentModel.id
		}
	}

	get schema() {
		return fieldsBuilder(NOTE_FORM_SCHEMA(this.intl, this.args.config.module), this.intl, null, null, null, null,
			(fields, intl, fieldMap) => {
				let formSchema = [];
				fields.forEach(field => {
					let fieldConfig = fieldMap[field.fieldType](field, intl, field);

					if(this.args.actionType === 'edit' && field.name === 'notifyEmails') {
						fieldConfig.editable = false;
					}

					formSchema.push(fieldConfig);
				});
				return formSchema;	
			}
		);
	}

	get disableUpdate() {
		return this.saveNote.isRunning || this.attachments?.isAny('taskInstance.isRunning');
	}

	_filterAttachments() {
		if (this.cloudAttachments.length) {
			const clouldAttachments = this.cloudAttachments
				.map(({ attachmentUrl, name, provider } = {}) => ({ attachment_url: attachmentUrl, name, provider }));
			this.model.set('cloudAttachments', clouldAttachments);
		}

		if(this.attachments.length) {
			const validAttachments = this.attachments
				.filter((file) => !file.limitError && file.id)
				.map((file) => this.store.peekRecord('attachment', file.id));

			this.model.set('attachments', validAttachments);
		}
	}

	@action
	onFocusIn() {
		this.ctrlEnterService.initialize({
			container: '.note-form-modal',
			submitBtnSelector: '.note-form-modal button[type="submit"]'
		});
	}

	@action
	onFileSelected(selectedFiles) {
		this.attachments.pushObjects(selectedFiles);
		this.model.send('becomeDirty');
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
	}

	@action
	onCloudFileSelected(file) {
		this.cloudFiles.pushObject(file);
		this.cloudAttachments.pushObject(file);
		this.model.send('becomeDirty');
	}

	@action
	deleteCloudFile(file) {
		this.cloudFiles.removeObject(file);
		this.cloudAttachments.removeObject(file);
	}

	@action
	update(model, property, value) {
		if(property === 'notifyEmails') {
			// search endpoint standardization required
			value = value.map(entity => ({ value: entity.details || entity.id || entity.value }));
		}
	
		set(model, property, value);
	}

	@action
	onNoteTypeChange(noteType) {
		this.selectedNoteType = noteType.id;

		this.isPrivate = noteType.id === 'private';
		this.model.private = this.isPrivate;
	}

	@action
	closeAction() {
		this.args.closeAction();
	}

	@task(function* () {
		
		// Helps in wrapping editor content with account font settings, via custom event
		let froalaEditorEl = document.getElementById(NOTE_FORM_FROALA_ID);
		sendEvent(froalaEditorEl, 'wrapFont');

		try {
			let { validations } = yield this.model.validate();

			this._filterAttachments();

			if (validations.isValid) {
				let isNew = this.model.isNew;
				let res = yield this.model.save({ adapterOptions: this.parentModelConfig });

				if(res) {
					this.flashMessages.success(this.intl.t(`fs.common.modules.notes.${isNew ? 'created' : 'updated'}`));
					this.args.callback(this.model);
				}
			}
		} catch(e) {
			if(e?.errors[0]?.detail?.code === 'invalid_value') {
				this.flashMessages.danger(this.intl.t('fs.validation.invalid_value', { 
					property: capitalize(e?.errors[0]?.detail?.field)
				}));
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		}
	}).drop() saveNote;
}
