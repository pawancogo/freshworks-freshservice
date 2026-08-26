import { getContext } from '@ember/test-helpers';
import Service from '@ember/service';
import { A } from '@ember/array';
import { POD_LIST_NAMES } from 'freshservice/constants/marketplace-util';

const DEFAULT_FONT_SETTINGS = {
	'font-family': '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
	'font-size': '14px'
};
const DEFAULT_INSTALLED_APPS = {}; // (box, dropbox, freshrelease, google_drive, service_bot_slack)

const SYSTEM_USER = {
  id: 2,
  name: 'System'
};

const getAccountStub = () => {
	return Service.extend({
		id: 1,
		name: 'Test Account',
		features: A([]),
		temp_features: A([]),
		dateFormat: 1,
		timeFormat: '12h',
		language: 'en',
		installedApps: DEFAULT_INSTALLED_APPS,
		secondaryLanguages: A([]),
		pod: 'poduseast1',
		workspace_level_app_installation_enabled: false,
		EmailFontSettings: DEFAULT_FONT_SETTINGS,
		freddyFeatures: A([]),
		systemUser: SYSTEM_USER,
		workspaces: A([]),
		mode: 'itsm',
		isD42Enabled: false,

		get tinyMceHostingMode() {
			return this.accountData?.tinymce_editor_hosting_mode === 'cloud' ? 'cloud' : 'self-hosted';
		},
		
		dewStylesPath: '/test/dew-styles',
		getTinyMceContentCss() {
			const base = this.dewStylesPath;
			return [`${base}/colors.css`, `${base}/numbers.css`];
		},

		getPodRegion() {
			return POD_LIST_NAMES[this.pod.toLowerCase()];
		},

		hasFeature(feature) {
			return this.features.indexOf(feature) > -1;
		},

		get isHamEnabled() {
			return this.isD42Enabled ? this.hasFeature('hardware_asset_management') : this.hasFeature('cmdb');
		},

		get isSamEnabled() {
			return this.isD42Enabled ? this.hasFeature('software_asset_management') : this.hasFeature('cmdb');
		},

		get isAssetManagementEnabled() {
			return this.isD42Enabled
				? (this.hasFeature('hardware_asset_management') || this.hasFeature('software_asset_management'))
				: this.hasFeature('cmdb');
		},

		hasAnyFeature(...features) {
			return features.some((feature) => this.features.includes(feature));
		},

		hasAllFeatures(...features) {
			return features.every((feature) => this.features.includes(feature));
		},

		hasTempFeature(feature) {
			return this.temp_features.indexOf(feature) > -1;
		},

		getCsrfToken: () => {
			let token = 'emberTesting';
			return token;
		},

		hasWorkspaceFeature(feature) {
			return this.features.indexOf(feature) > -1;
		},

		hasFreddyConfig(config) {
			return this[`${config}_enabled`] === true;
		},

		getWorkspaceNameById(id) {
			const workspace = this.workspaces.find(workspace => workspace.id === id);
			return workspace?.name;
		}
	});
};

const stubCurrentAccount = (extendService = {}) => {
	let context = getContext();
	let { owner } = context;

	let currentAccountService = getAccountStub().extend(extendService);

	owner.unregister('service:current-account');
	owner.register('service:current-account', currentAccountService);
};

export { stubCurrentAccount };
