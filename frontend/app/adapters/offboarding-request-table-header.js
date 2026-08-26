import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class OffboardingRequestTableHeaderAdapter extends TableHeaderAdapter {
	module = 'offboarding_request'; 	// Generates: `/api/_/offboarding_requests/headers`

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}
}
