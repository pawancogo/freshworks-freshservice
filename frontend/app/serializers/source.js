import ApplicationSerializer from './application';

//TODO: This file will be removed once, source name is changed in the backend.
export default class SourceSerializer extends ApplicationSerializer {

  normalizeResponse(store, primaryModelClass, payload) {
		if (payload.sources) {
			payload.sources.forEach((source) => {
        if(source.name == 'Custom Integration') {
          source.name = 'Webhook'
        }
      });
		} 
		return super.normalizeResponse(...arguments);
  }

}
	