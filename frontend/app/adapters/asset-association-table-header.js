import ApplicationAdapter from './application';

export default class AssetAssociationTableHeaderAdapter extends ApplicationAdapter {
    urlForFindAll() {
        return `${this.host}/asset-associations/personalise-columns`;
    }
}
