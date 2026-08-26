import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import translatePaths from 'freshservice/utils/translate-path-value';
import { reads } from 'macro-decorators';
import { assert } from '@ember/debug';
import { tracked } from '@glimmer/tracking';
import { EDIT_TEMPLATE_TITLE_FIELDS } from 'freshservice/constants/froala-editor/post-incident-report-template';

/**
 * Component to handle the edit title modal form.
 * This component is responsible for initializing the form fields, handling form submission,
 * and managing the state of the modal.
 */
export default class EditTitleComponent extends Component {
	@service intl;
	@service flashMessages;

	@reads('args.model') model;

	@tracked originalTitle = null;

	constructor() {
		super(...arguments);
		// Mandatory arguments check
		assert('Model is required', this.model);

		let fields = translatePaths(EDIT_TEMPLATE_TITLE_FIELDS, this.intl);
		this.originalTitle = this.model.title;
		this.formSchema = {
			name: 'edit-modal-form',
			formOptions: { class: 'ember-form' },
			fields,
		};
	}

	/**
	 * Action to handle the cancellation of the modal.
	 * Calls the hideTitleFormModal action with false to close the modal.
	 */
	@action
	onCancelModal() {
		this.args.hideTitleFormModal(false);
		set(this.model, 'title', this.originalTitle);
	}

	/**
	 * Action to save the title of the model.
	 * Calls the saveTitle method on the model with the current title.
	 * Displays a success message if the save is successful,
	 * and handles any errors that occur during the save process.
	 */
	@action
	async onSave() {
		try {
			const { validations } = await this.model.validate('title');
			if (validations.isValid) {
				this.args.hideTitleFormModal(false);
				await this.model.saveTitle({ title: this.model.title });
				this.flashMessages.success(
					this.intl.t('fs.post_incident_report.templates.edit_template_success')
				);
			}
		} catch (error) {
			let errorMessage = this.intl.t('fs.errors.something_went_wrong');
			const validationErrorCode = error.errors?.[0]?.code;

			if (validationErrorCode) {
				errorMessage = this.intl.t(
					`fs.post_incident_report.templates.errors.${validationErrorCode}`
				);
			}
			this.flashMessages.danger(errorMessage);
		}
	}
}
