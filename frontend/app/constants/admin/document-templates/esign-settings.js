const ESIGN_PROVIDER_FIELD_OPTIONS = {
	hasGroupOptions: true
};

const NATIVE_APP = {
	id: '0',
	name: 'Freshservice',
	iconUrl: '/a/assets/images/app-common/freshservice.svg',
	esignEnabled: true,
	appEnabled: true,
	isDisabled: false
}

const WORKSPACE_DEFAULT_ESIGN_PROVIDER_ID = -1;

const NATIVE_APP_FREE_CREDITS = 30;

const API_URLS = {
	GET_DEFAULT_ESIGN_PROVIDER_URL: 'workspaces/{workspaceId}/esign_settings',
	GET_ESIGN_METERING_INFO_URL: 'document_templates/e_sign_consumption',
	GET_ANALYTICS_DATA_URL: 'document_templates/fetch_usage_widget'
};

const MKP_ROUTE_URLS = {
	MANAGE_APPS: '/a/admin/marketplace/gallery?route=installed_apps'
}

const APP_TYPES = ['native', 'custom'];

const getEsignProviderGroupOptions = function(intl){
	return [
		{
			name: 'native',
			options: [NATIVE_APP],
			groupName: intl.t('fs.module_admin.document_templates.esign_settings.native')
		},
		{
			name: 'custom',
			options: [],
			groupName: intl.t('fs.module_admin.document_templates.esign_settings.custom_apps')
		}
	];
}

export {
	ESIGN_PROVIDER_FIELD_OPTIONS,
	NATIVE_APP,
	API_URLS,
	WORKSPACE_DEFAULT_ESIGN_PROVIDER_ID,
	MKP_ROUTE_URLS,
	NATIVE_APP_FREE_CREDITS,
	APP_TYPES,
	getEsignProviderGroupOptions
}
