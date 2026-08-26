import { attr } from '@ember-data/model';

import PlanningFieldModel from './planning-field';

export default class ChangeReviewModel extends PlanningFieldModel {
	@attr('number') changeId;
}