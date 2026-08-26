import TopbarComponent from '../topbar/component';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class TopbarNewComponent extends TopbarComponent {
	// Add any new properties or methods here

	get settingsLink() {
		return `/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}/admin/home`;
	}

}