import PostIncidentReportTemplatesFormRoute from './form';
import { inject as service } from '@ember/service';

/**
 * Route for creating a new Post Incident Report (PIR) template.
 * Extends the form route to reuse shared logic for handling templates.
 */
export default class PostIncidentReportTemplatesNewRoute extends PostIncidentReportTemplatesFormRoute {
	@service flashMessages;
	@service intl;
	@service store;
	@service('post-incident-report-templates') pirTemplatesService;

	/**
	 * Getter for the template title.
	 * Retrieves the title of the template from the PIR templates service.
	 * @returns {String} The title of the template.
	 */
	get templateTitle() {
		return this.pirTemplatesService.templateTitle;
	}

	/**
	 * Hook executed before the model is loaded.
	 * Validates whether the user is allowed to create or upload a template.
	 * If not allowed, displays an error message and redirects to the templates list page.
	 * @param {Object} transition - The transition object for the route.
	 */
	beforeModel(transition) {
		super.beforeModel(transition);
		const { upload, create } = this.pirTemplatesService.templateType;

		if (!this.templateTitle || !(upload || create)) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('admin.post-incident-reports.manage.templates');
			return;
		}
	}

	/**
	 * Model hook for the route.
	 * Prepares the data required for creating a new PIR template.
	 * @returns {Object} An object containing the new PIR template and a flag indicating if it is an uploaded template.
	 */
	async model() {
		await Promise.all([this.getFormPromises()]);
		const pirTemplate = this.store.createRecord(
			'post-incident-report-template',
			{
				title: this.templateTitle,
			}
		);

		return {
			pirTemplate,
			isUploadedTemplate: this.pirTemplatesService.templateType?.upload,
		};
	}
}
