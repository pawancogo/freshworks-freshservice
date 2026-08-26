/* eslint-disable ember/no-controller-access-in-routes */
import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { setModuleTab } from 'freshservice/utils/set-module-tab';
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';

export default class TasksRoute extends Route {
  @service fetch;
  @service currentUser;
  @service currentAccount;
  @service('tasks') tasksService;

  get canViewTaskDashboard() {
    return this.currentUser.hasAbilities(['manage_tickets', 'view_problems', 'view_changes', 'view_releases', 'view_projects', 'manage_ticket_tasks']);
  }

  beforeModel(transition) {
    if ( !(this.canViewTaskDashboard) ) {
      transition.abort();
      openUrl('403.html');
    }

    // Ember to ember transition set module tab
    if(transition?.from) {
      setModuleTab(transition.targetName);
    }

	// Clear query hash when default_query->0 to support hidden filter view : Handled for dashboard redirection
	if(+transition.to?.queryParams?.default_query === 0) {
		this.tasksService.clearViewQueryHash();
		this.tasksService.clearPageParams();
		try {
			let viewName = transition?.to?.params?.view;
			let controller = this.controllerFor(MODULE_CONFIG.viewRoute);
			let view = this.store.peekRecord(MODULE_CONFIG.moduleViewModel, viewName);
			view && view.rollbackAttributes();
			controller.resetViewQueryParams();
			return this.transitionTo(MODULE_CONFIG.viewRoute, viewName, {
				queryParams: controller.queryParams.reduce((prev, cur) => ({ ...prev, [cur]: undefined, default_query: 0 }), {})
			});
		} catch {
			return this.transitionTo(MODULE_CONFIG.viewRoute, MODULE_CONFIG.defaultView);
		}
	}

    // when directly hit /a/tasks redirected to view route
    if (transition?.targetName === EMBER_ROUTES.tasks.index.name) {
      transition.targetName = EMBER_ROUTES.tasks.view.index.name;
      this.transitionTo(transition.targetName, { queryParams: transition?.to?.queryParams });
    } else if(+transition.to?.queryParams?.default_query === 1) {
      this.tasksService.clearViewQueryHash();
    } else {
      this.transitionTo('tasks.view');
    }
  }
}
