import { attr, belongsTo } from '@ember-data/model';

import PlanningFieldModel from 'freshservice/models/planning-field';

export default class ChangePlanningFieldModel extends PlanningFieldModel {
	@attr('number') changeId;
	@belongsTo('change', { async: false }) change;
}