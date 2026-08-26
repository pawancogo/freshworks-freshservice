import ApplicationSerializer from './application';

export default class MaintenanceWindowSerializer extends ApplicationSerializer {
  serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

    //TODO:ITOM:SM To be removed. handle change_event by the maintenance window model itself
    if(snapshot.adapterOptions?.createMaintenanceWindow) {
      json = {
        change_window: { ...json, change_event: {
          additional_info: {},
          criteria: null
        }}
      };
    }
		
		return json;
	}
}
