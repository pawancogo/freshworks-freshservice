import EmberObject from '@ember/object';
import classic from 'ember-classic-decorator';

@classic
export default class RecentActivitiesCustomModel extends EmberObject {
    object_id = "";
    object_type = "";
    title = "";
    performer = "";
    performed_at = "";
    actions = "";
}
