import ApplicationAdapter from "./application";

export default class AssociatedAssetAdapter extends ApplicationAdapter {

    urlForQuery(query){
        let moduleName = query.moduleName;
        let ticketId = query.ticketId;
        delete query.moduleName;
        delete query.ticketId;
        return `${this.host}/${moduleName}/${ticketId}/associated_assets`;
    }

}
