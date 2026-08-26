import ApplicationSerializer from './application';
import { Collection } from 'ember-cli-mirage';

export default ApplicationSerializer.extend({

	serialize(object) {
        
		if(object.models){
			const sites = new Collection('site', object.models);
			return {sites: sites.models};
		}

		object.attrs.id = object.attrs.url;

		return object;
	}

});