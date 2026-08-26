const SIDEBAR_KEY = 'fs.portals.list.sidebar';

const MSP_SIDE_BAR = [
	{
		title: `${SIDEBAR_KEY}.title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.msp_desc1`,
			},
			{
				text: `${SIDEBAR_KEY}.msp_desc2`,
			}
		]
	},
];

const LEGACY_SA_MSP_SIDE_BAR = [
	{
		title: `${SIDEBAR_KEY}.title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.sa_msp_desc`,
			},
			{
				text: `${SIDEBAR_KEY}.msp_desc2`,
			}
		]
	},
	{
		title: `${SIDEBAR_KEY}.support_settings_title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.support_settings_desc`,
			}
		]
	},
	{
		title: `${SIDEBAR_KEY}.email_title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.sa_msp_email_desc`,
			}
		]
	}
];

const MULTIPORTAL_SIDE_BAR = [
	{
		title: `${SIDEBAR_KEY}.title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.multiportal_desc`,
			},
			{
				text: `${SIDEBAR_KEY}.ssl_desc`,
			}
		],
		link: {
			url: '', // TODO: Add the link to the article
			name: 'fs.common.learn_more',
			withoutIcon: true
		}
	}
];

const LEGACY_MA_MSP_SIDE_BAR = [
	{
		title: `${SIDEBAR_KEY}.title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.ma_msp_desc`,
			},
			{
				text: `${SIDEBAR_KEY}.msp_desc2`,
			}
		]
	},
	{
		title: `${SIDEBAR_KEY}.support_settings_title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.support_settings_desc`,
			}
		]
	},
	{
		title: `${SIDEBAR_KEY}.email_title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.ma_msp_email_desc`,
			}
		]
	}
];

const LEGACY_SIDE_BAR = [
	{
		title: `${SIDEBAR_KEY}.title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.desc`,
			}
		]
	},
	{
		title: `${SIDEBAR_KEY}.support_settings_title`,
		description: [
			{
				text: `${SIDEBAR_KEY}.support_settings_desc`,
			}
		]
	},
	{
		title: `${SIDEBAR_KEY}.email_title`,
		description: [
			{
				text: `fs.portals.list.sidebar.ma_msp_email_desc`,
			}
		]
	}
];

const DEFAULT_PORTAL_LIST_PER_PAGE = 30;

const CUSTOM_PER_PAGE_OPTIONS = [30, 50, 80, 100];

const TRIAL_ACCOUNT_MAX_PORTALS = 3;

export {
	MSP_SIDE_BAR,
	LEGACY_SIDE_BAR,
	LEGACY_MA_MSP_SIDE_BAR,
	LEGACY_SA_MSP_SIDE_BAR,
	DEFAULT_PORTAL_LIST_PER_PAGE,
	CUSTOM_PER_PAGE_OPTIONS,
	TRIAL_ACCOUNT_MAX_PORTALS,
	MULTIPORTAL_SIDE_BAR
}