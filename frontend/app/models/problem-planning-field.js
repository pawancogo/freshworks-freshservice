import { attr, belongsTo } from '@ember-data/model';
import PlanningFieldModel from './planning-field';

export default class ProblemPlanningFieldModel extends PlanningFieldModel {
	@attr('number') problemId;
	@belongsTo('problem', { async: false }) problem;
}