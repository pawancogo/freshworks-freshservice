const STS_CONFIG_NAME = 'similar_incident_suggester';
const STS_BANNER_QUERY_PARAM = 'scrollto_sts_banner';

const shouldShowStsConsentBanner = (currentAccount) => {
	return Boolean(
		currentAccount.hasTempFeature('ai_copilot_sts_geo_slider') &&
		currentAccount?.isFreddyCopilotEnabled &&
		!currentAccount?.hasFreddyConfig('geo_limitation_consent') &&
		currentAccount?.isSimilarIncidentSuggesterEnabled
	);
};

const shouldHighlightStsSubConfig = (configName, route, currentAccount) => {
	return (
		configName === STS_CONFIG_NAME &&
		Boolean(route?.queryParams?.[STS_BANNER_QUERY_PARAM]) &&
		shouldShowStsConsentBanner(currentAccount)
	);
};

const shouldShowStsProcessingBadge = (currentAccount, freddyConfigsApiData = {}) => {
	const stsOnboarded = freddyConfigsApiData.sts_onboarded;
	const similarIncidentSuggester = freddyConfigsApiData.similar_incident_suggester;
	const featureEnabled = currentAccount.hasTempFeature('ai_copilot_sts_geo_slider');
	return Boolean(
		currentAccount.isFreddyCopilotEnabled &&
		currentAccount.hasFreddyConfig('geo_limitation_consent') &&
		!stsOnboarded &&
		similarIncidentSuggester &&
		featureEnabled
	);
};

export { shouldHighlightStsSubConfig, shouldShowStsConsentBanner, shouldShowStsProcessingBadge };
