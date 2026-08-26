import Component from '@glimmer/component';
import { SIDEBAR_CONTENT } from 'freshservice/constants/admin/status-page/common';
import { APP_NAME } from 'freshservice/constants/app-constants';

export default class AdminItomSidebarComponent extends Component {
	appName = APP_NAME;

	get sidebarContent() {
		return SIDEBAR_CONTENT[(this.args.contentId).replace('-', '_')];
	}
}
