import ApplicationAdapter from './application';

export default class PipelineRunAdapter extends ApplicationAdapter {
	urlForQuery(query) {
		const { changeId } = query.adapterOptions;
		delete query.adapterOptions;

		return `${this.host}/changes/${changeId}/pipeline-runs`;
	}
}
