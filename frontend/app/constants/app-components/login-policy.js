const AUTH_MODES = {
	password: {
		label: 'fs.login_policy.auth_modes.freshworks',
		icon: 'freshworks',
		opted: false
	},
	magiclink: {
		label: 'fs.login_policy.auth_modes.password_less',
		icon: 'link',
		opted: false
	},
	google: {
		label: 'fs.login_policy.auth_modes.google',
		icon: 'google',
		opted: false
	},
	sso: {
		label: 'fs.login_policy.auth_modes.sso',
		icon: 'lock-3',
		opted: false
	}
};

const AUTH_MODE_TYPES = [
	'password',
	'magiclink',
	'google',
	'sso'
];

const EXTERNAL_AUTH_MODES = [
	{
		label: 'fs.login_policy.auth_modes.magic_link',
		icon: 'email',
		opted: true
	}
]

export {
	AUTH_MODES,
	AUTH_MODE_TYPES,
	EXTERNAL_AUTH_MODES
};
