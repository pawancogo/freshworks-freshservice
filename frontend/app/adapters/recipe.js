import Connection from './connection';

export default class Recipe extends Connection {
    urlForQuery() {
        return `${this.host}/devops-platform/recipes`;
    }

    urlForCreateRecord(modelName, snapshot) {
        return `${this.urlForQuery()}?installed_application_id=${snapshot.adapterOptions.installedApplicationId}`;
    }

    urlForFindRecord(id) {
        return `${this.urlForQuery()}/${id}`;
    }

    urlForUpdateRecord(id, modelName, snapshot) {
        let recipeStatus = snapshot.adapterOptions.toggle ? 'start' : 'stop';
        return `${this.urlForQuery()}/${id}/${recipeStatus}?installed_application_id=${snapshot.adapterOptions.installedApplicationId}`;
    }
}
