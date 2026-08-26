import { attr, belongsTo } from '@ember-data/model';

import PlanningFieldModel from './planning-field';

export default class ReleasePlanningFieldModel extends PlanningFieldModel {
	@attr('number')releaseId;
	@belongsTo('release', { async: false }) release;
}