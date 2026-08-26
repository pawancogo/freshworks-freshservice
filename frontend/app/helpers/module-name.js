import Helper from '@ember/component/helper';

import { capitalize } from '@ember/string';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';

/*
  {{module-name 'ticket' capital=true plural=true}}
  {{module-name 'ticket' capital=true}}
  {{module-name 'ticket' plural=true}}
  {{module-name 'ticket'}}
*/

export default class ModuleName extends Helper {
  @service intl;

  compute([name], { capital=false, plural=false }) {
    let key = name;

    if(capital && plural) {
      key = pluralize(capitalize(name));
    } else if(capital && !plural) {
      key = capitalize(name);
    } else if(!capital && plural) {
      key = pluralize(name);
    }

    return this.intl.t(`fs.modules.${key}`);
  }
}