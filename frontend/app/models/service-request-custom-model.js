import EmberObject from '@ember/object';
import classic from 'ember-classic-decorator';

@classic
export default class ServiceRequestCustomModel extends EmberObject {
  type = '';
  subject = '';
  status = '';
}
