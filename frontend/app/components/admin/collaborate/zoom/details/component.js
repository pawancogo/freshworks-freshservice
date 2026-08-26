import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { LATEST_ZOOM_VERSION } from 'freshservice/constants/collaboration';

export default class AdminCollaborateZoomDetails extends Component {
	@service currentAccount;
	@service intl;

	@tracked isConfigured;
	zoom_config_url = `/integrations/zoom/oauth?redirect_url=${window.location.origin}/a/admin/collaborate`;
	appDetails = [
		{
			title: 'fs.collaborate.privacy_policy',
			svg: 'lock-3',
			iconClass: 'privacy-policy-icon',
		},
		{
			title: 'fs.collaborate.terms_of_use',
			svg: 'add-note',
		},
	];
	benefits = [
		{
			title: 'fs.collaborate.zoom.start_meeting_share',
		},
		{
			title: 'fs.collaborate.zoom.fetch_all_transcripts',
		},
		{
			title: 'fs.collaborate.zoom.collaborate_on_the_fly',
		},
	];

	constructor() {
		super(...arguments);
		const zoomApp = this.currentAccount.installedApps?.zoom;
		this.isConfigured = zoomApp?.app_version === LATEST_ZOOM_VERSION;
		if (zoomApp && !this.isConfigured) {
			this.zoom_config_url +=
				'&reauthorize=true&target_version=' + LATEST_ZOOM_VERSION;
		}
	}
}
