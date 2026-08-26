import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';
import { CLIENT_STATES } from '../constants/clients/common';

/*

  This helper retrieves the client state based on the provided name and can optionally translate it.
  It uses the CLIENT_STATES constant to map the name to its corresponding value.
  The translate option determines whether to return the translated string or the raw value.

  {{client-state 'active' translate=true}} ==> t('fs.clients.list.status.active') => "Active"
  {{client-state 'active' translate=false}} ==> CLIENT_STATES['active'] => "active"
  {{client-state 'inactive' translate=true}} ==> t('fs.clients.list.status.inactive') => "Inactive"
  {{client-state 'inactive' translate=false}} ==> CLIENT_STATES['inactive'] => "inactive"
  {{client-state 'archived' translate=true}} ==> t('fs.clients.list.status.archived') => "Archived"
  {{client-state 'archived' translate=false}} ==> CLIENT_STATES['archived'] => "archived"
  {{client-state 'active'}} ==> CLIENT_STATES['active'] => "active"
  {{client-state 'inactive'}} ==> CLIENT_STATES['inactive'] => "inactive"
  {{client-state 'archived'}} ==> CLIENT_STATES['archived'] => "archived"
*/

export default class ClientState extends Helper {
  @service intl;

  compute([name], {translate = false}) {
    let key = name;
    return translate ? this.intl.t(`fs.clients.list.status.${CLIENT_STATES[key]}`) : CLIENT_STATES[key];
  }
}