/** Mapping the action names used in BE, to names more readable in FE */
export const REPLY_USING_AI_OPTIONS = {
	SUGGEST_STEPS: 'generateArticleSummary',
	ACKNOWLEDGE: 'acknowledgement',
	REQUEST_INFO: 'more_info',
	REQUEST_CONFIRMATION: 'confirm_resolution',
	FOLLOW_UP: 'follow_up'
};

const additionalResponseSuggestions = (intl) => {
	return [
		{
			name: intl.t('fs.freddy_editor_copilot.more_responses.acknowledge'),
			path: REPLY_USING_AI_OPTIONS.ACKNOWLEDGE,
			channel: 'acknowledgementGenerator',
			disabled: false
		},
		{
			name: intl.t('fs.freddy_editor_copilot.more_responses.request_more_info'),
			path: REPLY_USING_AI_OPTIONS.REQUEST_INFO,
			channel: 'moreInforGenerator',
			disabled: false
		},
		{
			name: intl.t('fs.freddy_editor_copilot.more_responses.follow_up'),
			path: REPLY_USING_AI_OPTIONS.FOLLOW_UP,
			channel: 'followupGenerator',
			disabled: false
		},
		{
			name: intl.t('fs.freddy_editor_copilot.more_responses.confirm_resolved'),
			path: REPLY_USING_AI_OPTIONS.REQUEST_CONFIRMATION,
			channel: 'confirmResolutionGenerator',
			disabled: false
		}
	];
};

const generateResponseSuggester = {
	path: 'generateArticleSummary',
	channel: 'responseSuggester',
}

const channelMapping = {
	'acknowledgementGenerator': 'ackGenerated',
	'moreInforGenerator': 'moreInfoGenerated',
	'followupGenerator': 'followupGenerated',
	'confirmResolutionGenerator': 'resolutionGenerated',
	'responseSuggester': 'responseSuggested'
}

const payloadForResponseSuggestions = {
	'response_suggested': 'responseSuggested',
    'acknowledgement_generated': 'ackGenerated',
    'more_info_generated': 'moreInfoGenerated',
    'followup_generated': 'followupGenerated',
    'confirm_resolution_generated': 'resolutionGenerated'
}

export { additionalResponseSuggestions, generateResponseSuggester, channelMapping, payloadForResponseSuggestions };
