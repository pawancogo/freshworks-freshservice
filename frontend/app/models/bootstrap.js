import Model, { hasMany } from '@ember-data/model';

export default class BootstrapModel extends Model {
  @hasMany('agent', { async: false, inverse: null }) agents;
  @hasMany('group', { async: false, inverse: null }) groups;
}
