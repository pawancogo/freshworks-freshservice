import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { FREDDY_STATES } from 'freshservice/constants/post-incident-report';

export default class PostIncidentReportFormFreddyBanner extends Component {
	@reads('args.ticketModel') ticketModel;
	@reads('args.selectedTemplate') selectedTemplate;

	@service flashMessages;
	@service intl;
	@service('sockets.pir-form-rts') pirFormRts;

	get isInprogress() {
		return this.args.state === FREDDY_STATES.IN_PROGRESS;
	}

	get isNotInitiated() {
		return this.args.state === FREDDY_STATES.NOT_INITIATED;
	}

	get isPirRtsNotConnected() {
		return !this.pirFormRts.isConnected;
	}

	@action
	async generatePIR() {
		const context = {
			channel_name: this.pirFormRts.getChannelName(),
			ti: this.pirFormRts.getTracerIndex()
		};

		if(this.selectedTemplate) {
			context['post_incident_report_template_id'] = this.selectedTemplate.id;
			context['is_related_incident_enabled'] = this.selectedTemplate.isRelatedIncidentEnabled;
		}

		const generateParams = {
			regenerate: false,
			context,
			target_lang: 'en'
		};
		this.pirFormRts.subscribeChannels();
		const response = await this.ticketModel.generatePirSummary(generateParams).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
		if(response?.success) {
			this.args.updateState(FREDDY_STATES.IN_PROGRESS);
		}
	}
}
