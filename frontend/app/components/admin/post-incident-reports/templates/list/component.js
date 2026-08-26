import ListComponent from 'freshservice/Class/components/list';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { PRIMARY_STATUS, MAX_TEMPLATES_COUNT } from 'freshservice/constants/admin/post-incident-reports/templates';

/**
 * PostIncidentReportTemplatesComponent is responsible for managing and displaying
 * post-incident report templates. It extends the ListComponent to inherit functionality
 * for fetching, toggling, deleting, exporting, and marking templates as primary.
 *
 * @class PostIncidentReportTemplatesComponent
 * @extends ListComponent
 * @param {Object} config - Configuration object for the component.
 * @param {String} config.moduleName - The name of the module for which templates are managed.
 * @param {String} config.export - The method name for exporting templates.
 * @param {String} config.markAsPrimary - The method name for marking templates as primary.
 * @param {String} config.messages - toaster notifications for various actions.
 */

export default class PostIncidentReportTemplatesComponent extends ListComponent {

	primaryStatus = PRIMARY_STATUS;

	@tracked showCreateModal = false;

	get filteredList() {
		return this.itemsList.filter?.(item => !item.isNew) || [];
	}

	get isNewTemplateButtonDisabled() {
		return this.filteredList.length >= MAX_TEMPLATES_COUNT;
	}

	constructor() {
		const config = {
			moduleName: 'post-incident-report-template',
			actions: {
				export: {
					memberAction: 'export',
					success_msg_key:
						'fs.post_incident_report.templates.export_success',
					error_msg_key: 'fs.errors.something_went_wrong',
				},
				markAsPrimary: {
					memberAction: 'markAsPrimary',
					success_msg_key:
						'fs.post_incident_report.templates.mark_as_primary_success',
					error_msg_key: 'fs.errors.something_went_wrong',
				},
				toggle: {
					enable_msg_key:
						'fs.post_incident_report.templates.toggle.enable_success',
					disable_msg_key:
						'fs.post_incident_report.templates.toggle.disable_success',
					error_msg_key: 'fs.errors.something_went_wrong'
				},
				delete: {
					success_msg_key:
						'fs.post_incident_report.templates.delete.success',
					error_msg_key: 'fs.errors.something_went_wrong'
				}
			},
		};
		super(config, ...arguments);
	}

  @action
  openCustomTemplateSelectModal() {
    this.showCreateModal = true;
  }
}
