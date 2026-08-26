import { SLACK_MODULE_PREFIX } from 'freshservice/constants/admin/servicebot/slack';

const MSP_SLACK_SCREENSHOTS = intl => {
	return [
		{
			imageKey: 'resolve_support_requests',
			url: '/a/assets/images/slack-screenshots/resolve-support-requests.svg',
			altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.resolve_support_requests`)
		},
		{
			imageKey: 'create_ticket_form',
			url: '/a/assets/images/slack-screenshots/create-ticket-form.svg',
			altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.create_ticket_form`)
		},
		{
			imageKey: 'on_demand_concierge',
			url: '/a/assets/images/slack-screenshots/on-demand-concierge.svg',
			altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.on_demand_concierge`)
		}
	]
}

const MSP_SLACK_FEATURES_RENDER_ORDER = ['collaborate'];

export { MSP_SLACK_SCREENSHOTS, MSP_SLACK_FEATURES_RENDER_ORDER }
