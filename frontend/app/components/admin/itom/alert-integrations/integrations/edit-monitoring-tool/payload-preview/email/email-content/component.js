import Component from '@glimmer/component';

export default class AdminItomAlertIntegrationEditPayloadPreviewEmailContent extends Component {

	get sampleContent() {
		return this.args.model.emailSamplePayload[this.args.bodyKey];
	}

  get addEmailContentBtnText() {
    return this.args.bodyKey === 'body_text'
      ? 'fs.ams.admin.mtool.preview.add_email_sample_text'
      : 'fs.ams.admin.mtool.preview.add_email_sample_html';
  }
}
