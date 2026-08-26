import PostIncidentReportTemplatesFormRoute from './form';
import { inject as service } from '@ember/service';

/**
 * Route for editing a Post Incident Report (PIR) template.
 * Extends the form route to reuse shared logic for handling templates.
 */
export default class PostIncidentReportTemplatesEditRoute extends PostIncidentReportTemplatesFormRoute {
	@service flashMessages;
	@service intl;
	@service store;

	/**
	 * Model hook for the route.
	 * Fetches the PIR template to be edited and any additional data required for the form.
	 *
	 * @param {Object} params - The route parameters, including the template ID.
	 * @returns {Object} The PIR template model to be edited.
	 */
	async model(params) {
		try {
			const { id } = params;
			let [postIncidentReportTemplateModel] = await Promise.all([
				this.store.findRecord('post-incident-report-template', id),
				this.getFormPromises(),
			]);
			return postIncidentReportTemplateModel;
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			this.transitionTo('admin.post-incident-reports.manage.templates');
		}
	}
}
