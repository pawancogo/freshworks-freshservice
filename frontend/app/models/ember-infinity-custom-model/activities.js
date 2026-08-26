import EmberObject from '@ember/object';
import classic from 'ember-classic-decorator';

@classic
export default class ActivitiesCustomModel extends EmberObject {
    actor = "";
    content = "";
    sub_contents = "";
    created_at = "";
}