import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class PostIncidentReportFormCustomTemplateBanner extends Component {
	@tracked intermediateSelectedTemplate;
	@tracked showChangeTemplateConfirmationPopup = false;

	@action
	onSelectTemplate(template) {
		this.intermediateSelectedTemplate = template;
		this.showChangeTemplateConfirmationPopup = true;
	}

	@action
	cancelChangeTemplateDialog() {
		this.showChangeTemplateConfirmationPopup = false;
		this.intermediateSelectedTemplate = null;
	}

	@action
	submitChangeTemplateDialog() {
		this.showChangeTemplateConfirmationPopup = false;
		this.args.setTemplateData.perform(this.intermediateSelectedTemplate.id);
	}
}
