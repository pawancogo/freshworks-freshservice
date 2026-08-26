import FreshreleaseBaseAdapter from './freshrelease-base';
export default class IssueAdapter extends FreshreleaseBaseAdapter {
    // freshrelease/settings/fetch_issue
    urlForFindRecord(id, modelName, snapshot) {
        return `${this.host}/fetch_issue?placeholder[projectId]=${snapshot.adapterOptions.project_id}&placeholder[issueId]=${id}&query_params[include]=form`;
    }

    urlForUpdateRecord() {
        return `${this.host}/update-issue`;
    }
}
