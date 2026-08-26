import PostIncidentReportTemplatesFormRoute from './form';
import { inject as service } from '@ember/service';

/**
 * Route for cloning a Post Incident Report (PIR) template.
 * Extends the form route to reuse shared logic for handling templates.
 */
export default class PostIncidentReportTemplatesCloneRoute extends PostIncidentReportTemplatesFormRoute {
	@service store;
	@service intl;

	/**
	 * Model hook for the route.
	 * Fetches the PIR template to be cloned, creates a copy of it, and returns the cloned template.
	 *
	 * @param {Object} params - The route parameters, including the template ID.
	 * @returns {Object} The cloned PIR template.
	 */
	async model(params) {
		try {
			const { id } = params;
			let [pirTemplate] = await Promise.all([
				this.store.findRecord('post-incident-report-template', id, {
					reload: true,
				}),
				this.getFormPromises(),
			]);
			const clonedTemplate = await pirTemplate.copy(
				false,
				pirTemplate.copyableOptions
			);
			return clonedTemplate;
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			this.transitionTo('admin.post-incident-reports.manage.templates');
			return;
		}
	}
}
