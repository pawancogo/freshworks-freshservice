import { TEAMS_MODULE_PREFIX } from 'freshservice/constants/admin/servicebot/msteams';

const MSP_MS_TEAMS_SCREENSHOTS = intl => {
	return [{
			url: '/a/assets/images/msteams-screenshots/create-tickets.svg',
			altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.create_tickets`)
		},{
			url: '/a/assets/images/msteams-screenshots/notifications.svg',
			altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.notifications`)
		}
	]
}

const MSP_MS_TEAMS_FEATURES_RENDER_ORDER = ['collaborate'];

const MSP_MS_TEAMS_EXCLUDE_FEATURES = (currentAccount, currentUser) => ({
	agent: {
		service_request: {
			hasAbility: currentAccount.hasFeature('service_catalog')
		},
		agent_change_approval: {
			hasAbility: currentAccount.hasFeature('itil_modules') && currentUser.hasAbilities(['create_changes', 'manage_changes'])
		}
	},
	requester: {
		requester_service_request_approval: {
			hasAbility: currentAccount.hasFeature('service_catalog')
		},
		requester_change_approval: {
			hasAbility: currentAccount.hasFeature('itil_modules') && currentUser.hasAbilities(['create_changes', 'manage_changes'])
		}
	}
})

export { MSP_MS_TEAMS_SCREENSHOTS, MSP_MS_TEAMS_FEATURES_RENDER_ORDER, MSP_MS_TEAMS_EXCLUDE_FEATURES }
