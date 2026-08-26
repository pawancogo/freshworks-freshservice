import ApplicationSerializer from './application';

export default class SiteSerializer extends ApplicationSerializer {
	primaryKey = 'url';
}
