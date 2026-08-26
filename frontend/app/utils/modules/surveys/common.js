import { ITIL_SURVEY_ROUTES, SURVEY_ROUTE_CHANGE, SURVEY_EDIT_REGEX, GLOBAL_SURVEY_URL } from 'freshservice/constants/survey-serv';
import { openUrl } from 'freshservice/utils/common';

const handleSurveyServRoute = (data, router, tabSwitchCb, currentWorkspaceId, intl) => {
	const changeRouteTo = data?.detail?.type;
	const changeRoutePath = data?.detail?.path;
	const workspaceId = data?.detail?.data?.currentWorkspaceId
	const surveyId = changeRoutePath?.match(SURVEY_EDIT_REGEX)?.[1];

	//Usecase - if the user is different workspace, if he clicks on global survey link in accordian view.
	if(workspaceId && currentWorkspaceId !== workspaceId) {
		const globalSurveyUrl  = intl.formatMessage(GLOBAL_SURVEY_URL, { survey_id: surveyId });
		return openUrl(globalSurveyUrl);
	}

	switch (changeRouteTo) {
		case SURVEY_ROUTE_CHANGE.edit:
			return router.transitionTo(ITIL_SURVEY_ROUTES.edit, surveyId);

		case SURVEY_ROUTE_CHANGE.list:
			return router.transitionTo(ITIL_SURVEY_ROUTES.list);

		case SURVEY_ROUTE_CHANGE.new:
			return router.transitionTo(ITIL_SURVEY_ROUTES.new);

		case SURVEY_ROUTE_CHANGE.tabSwitch:
			return tabSwitchCb(data);
			
		default:
			break;
	}
}


export { handleSurveyServRoute }