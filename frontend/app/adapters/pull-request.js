import ApplicationAdapter from './application';

export default class PullRequestAdapter extends ApplicationAdapter {
	urlForQuery(query) {
		const { changeId } = query.adapterOptions;
		delete query.adapterOptions;

		return `${this.host}/changes/${changeId}/pull-requests`;
	}
}
