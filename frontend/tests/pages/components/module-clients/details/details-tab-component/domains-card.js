import { clickable, create, text, isPresent } from 'ember-cli-page-object';

const emptyDomainsWarningContainer = '.empty-domain-warning';
const emptyDomainIcon = '.empty-domain-icon';
const noDomainWarningText = '.no-domain-warning';
const addEmailDomainButton = '[data-test-id="add-email-domain-from-widget"]';

export default create({
    emptyDomainsWarningContainer: isPresent(emptyDomainsWarningContainer),
    emptyDomainIcon: isPresent(emptyDomainIcon),
    noDomainWarningText: text(noDomainWarningText),
    addEmailDomainButtonPresent: isPresent(addEmailDomainButton),
    addEmailDomainButton: clickable(addEmailDomainButton),
});