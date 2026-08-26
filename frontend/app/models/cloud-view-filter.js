import ModuleViewModel from 'freshservice/models/module-view';

export default class CloudAssetViewFilterModel extends ModuleViewModel {
    
    /**
     * @description Added since ids are not added during json stringify 
     */
    toJSON() {
        let json = super.toJSON(...arguments);
        json.id = this.get('id');
        return json;
    }
}
