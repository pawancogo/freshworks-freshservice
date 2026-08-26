import { belongsTo } from '@ember-data/model';
import Group from 'freshservice/models/group';

export default class MSPGroup extends Group {
  @belongsTo('workspace', { async: false }) workspace;
}
