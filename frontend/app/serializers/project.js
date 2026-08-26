import ApplicationSerializer from './application';

export default class ProjectSerializer extends ApplicationSerializer {

    normalizeResponse(store, modelClass, payload, id, requestType) {
        if ('body' in payload) {
            payload = payload.body;
            delete payload.body;
        }
        return super.normalizeResponse(store, modelClass, payload, id, requestType);
    }
}
