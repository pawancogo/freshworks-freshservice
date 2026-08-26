import Component from '@glimmer/component';
import { EMBED_SETUP_LINK } from 'freshservice/constants/admin/status-page/embeds';

export default class AdminStatusPageEmbedsGenerateCodeComponent extends Component {
	embedSetupLink = EMBED_SETUP_LINK;

	get embedCode() {
		return this.args.model.embedCode(this.args.statusPageModel.statusPageUrl);
	}

	get headerPath() {
		return `fs.status_page.status_embeds.${this.args.embedType}.embed_code`;
	}
}
