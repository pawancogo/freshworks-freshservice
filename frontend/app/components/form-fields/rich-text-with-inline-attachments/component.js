import AttachmentActions from 'freshservice/Class/AttachmentActions';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { isEmpty, isPresent } from '@ember/utils';
import { A } from '@ember/array';
import { reads } from 'macro-decorators';
import { PLANNING_FIELDS_FROALA_TOOLBAR_OPTIONS, commandsAfter } from 'freshservice/constants/common/planning-fields/froala-options';

export default class FormFieldsRichTextWithInlineAttachmentsComponent extends AttachmentActions {

	@tracked showFieldEditor = false;
	@tracked attachments = A([]);
	@tracked focusOnInit = false;

	@service intl;
	@service store;

	@reads('args.model') model;

	constructor() {
		super(...arguments);

		this.attachments = this.model?.attachments.toArray();

		if(this.model?.sharedAttachmentIds?.length) {
			let sharedAttachments = this.store.peekAll('attachment')
				.filter(({id}) => this.model.sharedAttachmentIds.includes(+id));
			
			this.sharedAttachments.pushObjects(sharedAttachments);
		}
	}

	get fieldState() {
		return this.args.field.fieldState;
	}

	get emptyText() {
		return this.args.placeholder || this.intl.t('fs.common.add_label', {label: this.args.field.label});
	}

	get fieldOptions() {
		const fieldName = this.args.field.name.replaceAll('.', '_');
		const froalaId = `${fieldName}_froala_editor`;
		const setFocus = (e, focus) => {
			if(!e || !e?.target) return;

			const frElement = document.querySelector(`#${froalaId} .fr-element`);
			const frContainer = document.getElementById(`${froalaId}`)?.closest('.froala-container-with-attachments');

			if ((e.target === frElement) && frContainer) {
				focus ? frContainer.classList.add('focus') : frContainer.classList.remove('focus');
			}
		};

		const addedFieldOptions = {
			id: froalaId,
			focusOnInit: this.focusOnInit,
			events: {
				'focus': (e) => {
					setFocus(e, true);
					this.args.onToggleEditor?.(e);
				},
				'blur': (e) => {
					setFocus(e, false);
					this.toggleEditor(e);
				},
				'commands.after': commandsAfter
		  }
		};

		return {
			...PLANNING_FIELDS_FROALA_TOOLBAR_OPTIONS.fieldOptions,
			...addedFieldOptions,
			height: 100
		};
	}

	get showEditor() {
		const hasDescription = isPresent(this.model?.description?.toString());
		const hasAttachments = isPresent(this.attachments); // Using this.attachments instead of this.model.attachments because this.model.attachments will not contain failed and inprogress attachments where as this.attachments will contains all
		const hasSharedAttachments = isPresent(this.sharedAttachments);

		const hasValue = hasDescription || hasAttachments || hasSharedAttachments;
		return hasValue || (this.args.showFieldEditor || this.showFieldEditor);
	}

	get errorClass() {
		/** 
		 * Adding 'form-field--has-errors' class brings the default auto-scroll-and-focus handling
		 * for the empty planning fields, during form submit
		 */
		return this.fieldState.inValid ? 'field-error form-field--has-errors' : '';
	}

	@action
	toggleEditor(event) {
		this.args.onToggleEditor?.(event);

		if (['click', 'focus'].includes(event?.type)) this.focusOnInit = true;

		// If showFieldEditor is passed from parent component, that will take precedence over component's showFieldEditor
		if (isEmpty(this.args.showFieldEditor)) this.showFieldEditor = event.type !== 'blur';
	}

	@action
	deleteSharedFile(targetFile) {
		super.deleteSharedFile(...arguments);

		this.model.sharedAttachmentIds?.removeObject(+targetFile.id);
	}
}

