import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import ticketDetail from 'freshservice/tests/pages/components/module-tickets/detail';

module('Integration | Component | app-components | description', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
        this.owner.lookup('router:main').setupRouter();
        this.server.loadFixtures('tickets');
        this.server.loadFixtures("users");
        this.server.loadFixtures("requesters");
	});

    test('Show description component if ticket has description', async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 17);
		this.model = mockTicket;

        await render(hbs`<AppComponents::Description 
                        @model              =   {{this.model}}
                        @moduleName			=	"ticket" />`);
        
        assert.ok(ticketDetail.descriptionContainerExists, "Ticket has description");
    });

    test('Show description component if ticket has attachment', async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 16);
		this.model = mockTicket;

        await render(hbs`<AppComponents::Description 
                        @model              =   {{this.model}}
                        @moduleName			=	"ticket" />`);
        
        assert.ok(ticketDetail.noDescriptionContent, "Ticket has no description data");
        assert.ok(ticketDetail.attachmentContainerExists, "Ticket has attachments");
        assert.ok(ticketDetail.descriptionContainerExists, "Ticket has description");
    });

    // Tickets with source: 3
    test('Show phone call data if ticket is created from freshcaller', async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 13);
		this.model = mockTicket;

        await render(hbs`<AppComponents::Description 
                        @model              =   {{this.model}}
                        @moduleName			=	"ticket" />`);
        
        assert.ok(ticketDetail.phoneCallContainerExists, "Freshcaller ticket contains phone call data");
    });

    // Tickets with source: 13
    test('Show employee onboarding data if ticket is created for Employee onboarding', async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 20);
		this.model = mockTicket;

        await render(hbs`<AppComponents::Description 
                        @model              =   {{this.model}}
                        @moduleName		    =	"ticket" />`);
        
        assert.ok(ticketDetail.eodContainerExists, "Employee onboarding ticket contains employee onboarding data");
    });

    test("Hide description conatiner if ticket doesnt have description content/attachmnets/phone call data/ Employee onboarding data", async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 369);
		this.model = mockTicket;

        await render(hbs`<AppComponents::Description 
                        @model              =   {{this.model}}
                        @moduleName         =	"ticket" />`);

        assert.ok(ticketDetail.descriptionContainerExists, "Ticket has no description/attachmnets/phone call data/ Employee onboarding data");
    });


});