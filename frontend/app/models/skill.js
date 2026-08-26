import Model, { attr } from '@ember-data/model';

export default class SkillModel extends Model {
  @attr('string') intent;
  @attr('string') entities;
}