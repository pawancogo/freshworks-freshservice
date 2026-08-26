import Controller from '@ember/controller';
import { action, set } from '@ember/object';

export default class AdminGchatSettingsController extends Controller {
  queryParams = ['setup'];
  setup = false;

  @action
  resetSetupParams() {
    set(this, 'setup', false);
  }
}

