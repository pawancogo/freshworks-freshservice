import ApplicationSerializer from './application';

export default class ServiceHealthStatusSerializer extends ApplicationSerializer {
	primaryKey = 'health_status_id';
}
