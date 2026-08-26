import FreshreleaseBaseAdapter from './freshrelease-base';

export default class ProjectAdapter extends FreshreleaseBaseAdapter {
    urlForQuery() {
        return `${this.host}/fetch_projects`;
    }
    
    urlForQueryRecord() {
        return `${this.host}/fetch_project`;
    }
}