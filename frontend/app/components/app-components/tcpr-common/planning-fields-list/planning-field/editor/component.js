import { A } from '@ember/array';
import { isEmpty } from '@ember/utils';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { buildValidations, validator } from 'ember-cp-validations';

import AttachmentActions from 'freshservice/Class/AttachmentActions';

import { getFroalaEditorContent } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';

import { PLANNING_FIELD_FORM_FIELD } from 'freshservice/constants/common/planning-fields';
import {
	PLANNING_FIELDS_FROALA_TOOLBAR_OPTIONS,
	commandsAfter
} from 'freshservice/constants/common/planning-fields/froala-options';

export default class AppComponentsTcprCommonPlanningFieldsListPlanningFieldEditorComponent extends AttachmentActions {
	@service intl;
	@service flashMessages;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
	@service marketplaceAdapter;

	@tracked editorModel;
	@tracked formSchema;
	@tracked attachments;
	@tracked editorLoaded;

	get isCreateAction() {
		return isEmpty(this.args.model);
	}

	get classNameForForm() {
		return `planning-field-form-${this.args.field.id}`;
	}

	get hasDescription() {
		return this.editorModel.description &&
			(
				this.editorModel.description !== '' &&
				this.editorModel.description.string !== ''
			);
	}

	get showCancelConfirmation() {
		return this.editorModel.isNew
			? this.hasDescription
			: this.editorModel.hasDirtyAttributes;
	}

	get isFieldEditable() {
		return this.args.field.fieldState.editable;
	}

	constructor() {
		super(...arguments);

		this.editorModel = this.args.model ||
			(
				this.args.customCreateModel?.() ||
				this.store.createRecord(`${this.args.parentModule}-planning-field`, { name: this.args.field.fieldName })
			);

		/**
		 * - If field is inValid, open the editor in error state by setting validations on the field.
		 * - `inValid` will be set from the parent if identified
		 *
		 * Ex: Change details page : PF mandated via BR/CLC + value is not present,
		 * 		 then the field will be set as `inValid=true` when user clicks on Update btn in property pane
		 */
		this.setValidations();

		this.populateFormSchema();

		this.setAttachmentProperties({ model: this.editorModel });
		this.attachments = this.editorModel.attachments.toArray();
	}

	populateFormSchema() {
		let editorFormFields = A([]);
		let formField = PLANNING_FIELD_FORM_FIELD;
		let fieldSchema = Object.assign({}, formField);

		if(fieldSchema.name === 'description') {
			fieldSchema.fieldOptions = this.getFroalaFieldOptions(this.args.field.fieldName);
			fieldSchema.fieldOptions.onEditorInsert = () => this.editorLoaded = true;
			fieldSchema.editable = this.isFieldEditable;
		}

		editorFormFields.push(fieldSchema);

		translatePaths(editorFormFields, this.intl);

		this.formSchema = {
			name: this.classNameForForm,
			formOptions: { class: this.classNameForForm },
			fields: editorFormFields
		};
	}

	setValidations() {
		let validationJSON = {
			description: [
				validator('presence', {
					value(model, attribute) {
						let value = model.get(attribute);
						if (value) return getFroalaEditorContent(value.toString());
						return value;
					},
					messageKey: 'fs.validation.required',
					presence: true,
					ignoreBlank: false
				})
			]
		};

		let validations = buildValidations(validationJSON);
		this.editorModel.reopen(validations);
	}

	getFroalaFieldOptions(fieldType) {
		const froalaId = `${fieldType}-planning-field-editor`;
		let addedFieldOptions = {};

		addedFieldOptions.id = froalaId;

		addedFieldOptions.events = {};
		addedFieldOptions.events['focus'] = (ev) => {
			ev && (ev.target === document.querySelector(`#${froalaId} .fr-element`) &&
							document.querySelector(`#${froalaId}`).classList.add('focus'));
		}
		addedFieldOptions.events['blur'] = (ev) => {
			ev && (ev.target === document.querySelector(`#${froalaId} .fr-element`) &&
							document.querySelector(`#${froalaId}`).classList.remove('focus'));
		}
		addedFieldOptions.events['commands.after'] = commandsAfter;

		return {
			...PLANNING_FIELDS_FROALA_TOOLBAR_OPTIONS.fieldOptions,
			...addedFieldOptions
		};
	}

	initCtrlEnterService() {
		this.ctrlEnterService.initialize({
			container: `.${this.classNameForForm}-container`,
			submitBtnSelector: `.${this.classNameForForm}-container .editor-action-btn.save-btn`
		});
	}

	get disableSaveBtn() {
		return !this.isFieldEditable || !this.editorModel.hasDirtyAttributes;
	}

	@action
	setAttachmentToModel() {
		const attachmentsIds = this.attachments.mapBy('id');
		const attachmentsToSet = this.store.peekAll('attachment').filter(({id}) => attachmentsIds.includes(id));
		this.editorModel.attachments.pushObjects(attachmentsToSet);
	}

	@task(function* saveFieldTask(field) {
		let { validations } = yield this.editorModel.validate();

		if(validations.isValid) {
			this.setAttachmentToModel();

			yield this.editorModel.save({
				adapterOptions: {
					moduleId: this.args.parentModel.id,
					name: field.fieldName,
					moduleName: this.args.parentModule
				}
			})
			.then(() => {
				this.flashMessages.success(field.custom ? field.successMsg : this.intl.t(this.args.field.successMsg));
				this.args.closeCb({ didSave: true });
			})
			.catch((err) => {
				let field = this.args.field;
				const formFieldHash = {
					'description': {
						label: field.custom ? field.title : this.intl.t(field.title)
					}
				}
				handleFormSubmitFailure(this.flashMessages, this.intl, err, formFieldHash);
			});
		} else {
			this.editorModel.hasErrors = true;
		}
	}).drop() saveFieldTask;

	@action
	onCancel() {
		this.editorModel.rollbackAttributes();
		set(this.editorModel, 'attachments', this.editorModel.attachments.filterBy('parentId'));
		this.args.closeCb({ didSave: false });
	}

	@action
	onFocusIn() {
		this.initCtrlEnterService();
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.ctrlEnterService.unInitialize();
	}
}
