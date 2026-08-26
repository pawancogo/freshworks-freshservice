import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import DomainsCard from 'freshservice/tests/pages/components/module-clients/details/details-tab-component/domains-card';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module(
  'Integration | Component | module-clients | details | details-tab-content | domains-card',
  function (hooks) {
    setupRenderingTest(hooks);
	  setupSinonSandbox(hooks);
    setupTranslations(hooks, {
      fs: {
        clients: {
          details: {
            cards: {
              titles: {
                domains: 'Domains',
              },
              email_doamin: {
                restriction_info: 'Restriction Info',
              }
            }
          },
        },
      },
    });

    hooks.beforeEach(function () {
		  this.sinon = getSinonContext();
    });

    test('it renders', async function (assert) {
      this.set('model', {
        domain: [{value: 'example.com'}, {value: 'test.com'}]
      });

      await render(hbs`
      		<ModuleClients::Details::DetailsTabContent::DomainsCard @model={{this.model}} />
        `);

      assert.dom('.domain-card').exists();
      assert.dom('.domain_body').exists();
      assert.dom('.email-domain-pill').exists({ count: 2 });
      assert.dom('.email-domain-pill').containsText('example.com');
      assert.dom('.email-domain-pill:nth-of-type(2)').containsText('test.com');
      assert.dom('.restriction-info-container').exists();
      assert.dom('.restriction-info-icon').exists();
      assert.dom('.restriction-info-message').hasText('Restriction Info');
    });

    test('it renders the title component with correct attributes', async function (assert) {
      this.set('model', {
        domain: ['example.com', 'test.com'],
      });

      await render(hbs`
            <ModuleClients::Details::DetailsTabContent::DomainsCard @model={{this.model}} />
        `);

      assert.dom('.widget--title-content').hasText('Domains');
      assert.dom('.dew-mail-box').exists();
    });

    test('it renders the empty domains view when no domains are present and shows add email domains button when showAddEmailDomainBtn is true', async function (assert) {
      assert.expect(6);
      this.set('model', {
        domain: []
      }); 

      this.toggleEditModal = this.sinon.stub();

      await render(hbs`
        <ModuleClients::Details::DetailsTabContent::DomainsCard 
          @model={{this.model}}
          @toggleEditModal={{this.toggleEditModal}}
          @showAddEmailDomainBtn={{true}}
        />
      `);

      assert.true(DomainsCard.emptyDomainsWarningContainer, 'Empty domains warning container is present');
      assert.true(DomainsCard.emptyDomainIcon, 'Empty domain icon is present');
      assert.equal(DomainsCard.noDomainWarningText, this.intl.t('fs.clients.email_domains.no_domain_added'), 'No domain warning text is correct');
      assert.true(DomainsCard.addEmailDomainButtonPresent, 'Add email domain button is present');

      await DomainsCard.addEmailDomainButton();
      assert.equal(this.toggleEditModal.callCount, 1, 'Toggle edit modal action is called once');
      assert.ok(this.toggleEditModal.calledOnce, 'Toggle edit modal action is called once');
    });

    test('it renders the empty domains view when no domains are present and doesnt show add email domains button when showAddEmailDomainBtn is false', async function (assert) {
      assert.expect(4);
      this.set('model', {
        domain: []
      });

      await render(hbs`
        <ModuleClients::Details::DetailsTabContent::DomainsCard 
          @model={{this.model}}
          @showAddEmailDomainBtn={{false}}
        />
      `);

      assert.true(DomainsCard.emptyDomainsWarningContainer, 'Empty domains warning container is present');
      assert.true(DomainsCard.emptyDomainIcon, 'Empty domain icon is present');
      assert.equal(DomainsCard.noDomainWarningText, this.intl.t('fs.clients.email_domains.no_domain_added'), 'No domain warning text is correct');
      assert.false(DomainsCard.addEmailDomainButtonPresent, 'Add email domain button is not present');
    })
  }
);
