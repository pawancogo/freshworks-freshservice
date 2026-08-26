// app/routes/not-an-msp-route.js
import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class NotAnMSPRoute extends Route {
  @service router;

  beforeModel(transition) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.router.transitionTo('dashboard.index');
  }
}
