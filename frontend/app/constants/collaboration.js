const REDIRECT_URL = `${window.location.origin}${window.location.pathname}`
const OAUTH_REDIRECT_URL = `${window.location.origin}/integrations/service_bot/slack/callback`

const ADMIN_CONFIG_URL = 'collaboration-config';

const MS_TEAMS_PATH = '/a/admin/msteams/settings';
const	SLACK_PATH = '/a/admin/slack/settings';
const SERVICEBOT_MS_TEAMS_PATH = '/integrations/msteams/oauth?app_upgrade=true';
const SERVICEBOT_SLACK_PATH = '/integrations/service_bot/slack/oauth?app_upgrade=true';
const MS_TEAMS_INSTALL_LINK = '/a/admin/msteams/install';
const SLACK_INSTALL_LINK = '/a/admin/slack/install';

const STATUS_PAGE_LOGO = 'status-page';

const APP_LIST = [
	{
		key: 'email',
		image: 'mail-box',
		titleKey: 'collab_widget.email.channel_type_email',
		component: 'app-components/collab-widget/tools/email/email-communication',
		showCommunicationId: null

	},
	{
		key: 'ms_teams',
		title: 'Teams',
		image: 'ms-teams',
		app_description: 'fs.collaborate.ms_teams_description',
		installLink: `/integrations/msteams/oauth?redirect_url=${REDIRECT_URL}?installed_app=ms_teams`,
		component: 'app-components/collab-widget/tools/ms-teams/collab-list',
		shouldReload: false,
		showInAdminConfig: true,
		shortTitle: 'MS Teams',
		fullTitle: 'Microsoft Teams',
		hideNotification: true,
		upgrade: {
			links: {
				learnMore: 'https://support.freshservice.com/support/solutions/articles/50000009458',
				authorize: `/integrations/msteams/oauth?redirect_url=${REDIRECT_URL}?installed_app=ms_teams`
			}
		}
	},
	{
		key: 'slack',
		title: 'Slack',
		image: 'slack',
		app_description: 'fs.collaborate.slack.slack_description',
		installLink: `/integrations/service_bot/slack/oauth?redirect_url=${REDIRECT_URL}?installed_app=slack`,
		component: 'app-components/collab-widget/tools/slack/collab-list',
		shouldReload: false,
		showInAdminConfig: true,
		upgrade: {
			links: {
				learnMore: 'https://support.freshservice.com/support/solutions/articles/50000009458',
				authorize: `/integrations/service_bot/slack/oauth?redirect_url=${OAUTH_REDIRECT_URL}?installed_app=slack`
			}
		},
		fullTitle: 'Slack'
	},
	{
		key: 'zoom',
		title: 'Zoom Meetings',
		image: 'zoom',
		app_description: 'fs.collaborate.zoom_description',
		isInstalledApp: true,
		tempFeature: 'zoom_integration',
		installLink: `/a/admin/collaborate/zoom/show`,
		unInstallMeetingText: 'fs.collaborate.zoom.uninstall_zoom_meeting',
		unInstallMeetingDetaisText: 'fs.collaborate.zoom.uninstall_zoom_meeting_details',
		detailsComponent: 'admin/collaborate/zoom',
		component: 'app-components/collab-widget/tools/zoom',
		showInAdminConfig: true,
		communicationImportDetails: {
			header: 'fs.collaborate.collab_widget.import.zoom.meeting_transcripts',
			headerCaption: 'fs.collaborate.collab_widget.import.zoom.add_zoom_note',
			additionalMessageTitle:
				'fs.collaborate.collab_widget.import.zoom.additional_message_title',
			communicationPreviewComponent:
				'app-components/collab-widget/tools/zoom/communication-preview',
			communicationDetailsFailed:
				'fs.collaborate.collab_widget.import.zoom.errors.failed_to_get_communications',
			communicationPreviewFailed:
				'fs.collaborate.collab_widget.import.zoom.errors.communication_preview_failed',
		},
	},
	{
		key: 'status_page',
		image: STATUS_PAGE_LOGO,
		class: 'status-page-tab',
		titleKey: 'fs.collaborate.status_pages.title',
		component: 'app-components/status-page/incident'
	}
];

const OPERATION_NOT_ALLOWED = 'operation_not_allowed';

const MS_TEAMS_AUTHORISED_STATUS = ['1', '2'];

const LATEST_ZOOM_VERSION = '2';

export {
	ADMIN_CONFIG_URL,
	APP_LIST,
	OPERATION_NOT_ALLOWED,
	MS_TEAMS_AUTHORISED_STATUS,
	MS_TEAMS_PATH,
	SLACK_PATH,
	SERVICEBOT_MS_TEAMS_PATH,
	SERVICEBOT_SLACK_PATH,
	MS_TEAMS_INSTALL_LINK,
	SLACK_INSTALL_LINK,
	LATEST_ZOOM_VERSION,
};
