import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import translatePaths from 'freshservice/utils/translate-path-value';
import { reads } from 'macro-decorators';
import { assert } from '@ember/debug';
import { tracked } from '@glimmer/tracking';
import {
	POST_INCIDENT_REPORT_FORM_FIELDS,
} from 'freshservice/constants/froala-editor/post-incident-report';

/**
 * Component to handle the subject form modal.
 * This component is responsible for initializing the form fields, handling form submission,
 * and managing the state of the modal.
 */
export default class SubjectFormComponent extends Component {
	@service intl;
	@service flashMessages;

	@reads('args.model') model;
	@reads('args.ticketModel') ticketModel;

	@tracked originalSubject = null;

	constructor() {
		super(...arguments);
		// Mandatory arguments check
		assert('Model is required', this.model);
		assert('Ticket model is required', this.ticketModel);

    const subjectField = POST_INCIDENT_REPORT_FORM_FIELDS.find(field => field.name === 'subject');
		this.originalSubject = this.model.subject;
		this.formSchema = {
			name: 'edit-modal-form',
			formOptions: { class: 'ember-form' },
			fields: translatePaths([subjectField], this.intl),
		};
	}

	/**
	 * Action to handle the cancellation of the modal.
	 * Calls the hideSubjectFormModal action with false to close the modal.
	 */
	@action
	onCancelModal() {
		this.args.hideSubjectFormModal(false);
		set(this.model, 'subject', this.originalSubject);
	}

	/**
	 * Action to save the subject of the model.
	 * Calls the saveSubject method on the model with the current subject.
	 * Displays a success message if the save is successful,
	 * and handles any errors that occur during the save process.
	 */
	@action
	async onSave() {
		const {
			validations: { isValid },
		} = await this.model.validate('subject');

		if (isValid) {
			try {
				await this.model.save({
					adapterOptions: {
						ticketId: this.ticketModel.displayId,
					},
				});
				this.flashMessages.success(
					this.intl.t(
						'fs.tickets.post_incident_report.edit_report_modal_success'
					)
				);
				this.args.hideSubjectFormModal(false);
			} catch (error) {
				let errorMessage = this.intl.t('fs.errors.something_went_wrong');
				const validationErrorCode = error.errors?.[0]?.code;

				if (validationErrorCode) {
					errorMessage = this.intl.t(
						`fs.tickets.post_incident_report.errors.${validationErrorCode}`
					);
				}
				this.flashMessages.danger(errorMessage);
			}
		}
	}
}
