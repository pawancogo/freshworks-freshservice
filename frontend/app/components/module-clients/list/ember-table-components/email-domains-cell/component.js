import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

export default class ModuleClientsListEmberTableComponentsEmailDomainsCellComponent extends Component {
    @reads('args.row.metadata.email_domains') emailDomains;

    @service intl;

    get canShowEmailDomains() {
        return this.emailDomains?.length > 0;
    }

    get remainingEmailDomains() {
        return this.emailDomains.slice(1);
    }

    get remainingEmailDomainsCount() {
        return this.remainingEmailDomains.length;
    }

    get ariaLabel() {
        return `${this.intl.t('fs.clients.email_domains.title')} : ${this.emailDomains.join(',')}`;
    }
}
