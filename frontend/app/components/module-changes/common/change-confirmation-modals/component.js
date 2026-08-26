import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

export default class ModuleChangesCommonChangeConfirmationModalsComponent extends Component {
  @service currentAccount;

  changePrefix = MODULE_CONFIG.changePrefix
}
