import Component from '@glimmer/component';

import { BADGE_STATE_MAPPINGS } from 'freshservice/constants/property';

export default class ModuleClientDetailsStateComponent extends Component {
  get modelState() {
    return this.args.modelState;
  }

  get stateCustomClass() {
    return BADGE_STATE_MAPPINGS[this.modelState];
  }
}
