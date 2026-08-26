import { attr } from '@ember-data/model';
import ModuleViewModel from 'freshservice/models/module-view';

export default class JourneyRequestFilterModel extends ModuleViewModel {
	@attr('boolean') advanced;
}
