import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class OnboardingRequestTableHeaderAdapter extends TableHeaderAdapter {
	module = 'onboarding_request'; 	// Generates: `/api/_/onboarding_requests/headers`

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}
}
