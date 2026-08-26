import ApplicationSerializer from 'freshservice/serializers/application';

export default class JourneyRequestPhaseSerializer extends ApplicationSerializer {
	primaryKey = 'display_id';
}