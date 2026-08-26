import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

export default class ModuleSolutionsInsightsKnowledgeCuesTableComponentsTicketLinkComponent extends Component {
    @service currentAccount;
    ticket_url = 'a/tickets';
}
