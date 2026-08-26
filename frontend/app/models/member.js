import Model, { attr } from '@ember-data/model';
import { belongsTo } from 'ember-data/relationships';

export default class MemberModel extends Model {
    @belongsTo('user',{async: false} ) user;
    @attr('string') colorCode;
}
