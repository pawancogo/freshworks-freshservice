import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { SAMPLE_DASHBOARD_IMG_PATH } from 'freshservice/constants/workspace/common';

export default class PreviewImage extends Component {
	@service currentAccount;

	constructor() {
		super(...arguments);
	}

	get previewImageUrl() {
		return SAMPLE_DASHBOARD_IMG_PATH[this.currentAccount.primaryWorkspaceTemplateType];
	}
}
