import Component from '@glimmer/component';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';

export default class AdminStatusPageEmailSettingsComponent extends Component {
	get settingsRoute() {
		return STATUS_PAGES_ROUTES.EMAIL_SETTINGS;
	}
}
