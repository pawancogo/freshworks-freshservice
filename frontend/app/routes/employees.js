import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class ModuleEmployeesIndexRoute extends Route {
  
  @service currentAccount;
  @service router;

  beforeModel(transition) {
    if (transition.targetName === 'employees.index') {
      this.router.transitionTo('employees.onboarding');
    }
  }
}