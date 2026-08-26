import Model from '@ember-data/model';
import attr from 'ember-data/attr';

export default class DkimConfigModel extends Model {
    @attr('string') email_domain;
    @attr('number') status;
}
