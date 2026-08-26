import Route from '@ember/routing/route';
import { openUrl } from 'freshservice/utils/common';

// TODO: This need to deleted once the ember modules got stabled version.

// HACK: Will use the route to reload the page when the customer got enabled the new ember UI
// when he is on the legacy page(without refreshed the browser). The code has been refering to the 
// legacy. So to freshup the new once we need to reload the browser state. 

export default class RedirectToOldDashboardRoute extends Route {
  async beforeModel() {
	  openUrl('helpdesk/dashboard');
  }
}
