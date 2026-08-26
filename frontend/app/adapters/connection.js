import ApplicationAdapter from './application';

export default class Connection extends ApplicationAdapter {
    get host() {
        return '/api/_'
    }

    urlForQuery() {
        return `${this.host}/devops-platform/connections`
    }

    urlForUpdateRecord(id, modelName, snapshot) {
        return `${this.urlForQuery()}/${id}?installed_application_id=${snapshot.adapterOptions.installedApplicationId}`;
    }

    urlForCreateRecord() {
        return this.urlForQuery();
    }

    //Delete record used for connection and recipe
    urlForDeleteRecord(id, modelName, snapshot) {
        return `${this.urlForQuery()}/${id}?installed_application_id=${snapshot.adapterOptions.installedApplicationId}`;
    }
}
