import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ticketDetail from 'freshservice/tests/pages/components/module-tickets/detail';
import { TICKET_SOURCE_MAPPING, TICKET_TYPE_MAPPING } from 'freshservice/constants/ticket';
import Service from '@ember/service';
const CURRENT_USER = {
    privileges: ['edit_ticket_properties'],
    language: "en"
};

module('Integration | Component | app-components | subject', function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(async function () {
        stubCurrentUser(CURRENT_USER);
        this.store = this.owner.lookup('service:store');
        this.owner.lookup('router:main').setupRouter();
        this.server.loadFixtures('tickets');
        this.server.loadFixtures("users");
        this.server.loadFixtures("requesters");
    });
    async function renderSubjectComponent() {
        await render(hbs`<AppComponents::Subject 
                        @model              =   {{this.model}}
                        @module				=	"ticket"
                        @parentModel		= 	{{this.parentTicketDetails}}
                        @sourceMapping		=	{{this.ticketSourceMapping}} 
                        @iconName			= 	{{this.iconName}}
                        @editPermission		= 	{{true}}
                        @deletePermission   =   {{true}}  
                        @formFieldsLoading	=   {{false}}/>`);
    }

    test('should show subject, ticket icon, requester details, source, cc email list', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 17);
        this.model = mockTicket;
        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);

        await renderSubjectComponent();
        assert.ok(ticketDetail.ticketIcon, "Ticket icon is visible");
        assert.ok(ticketDetail.ticketSubject, "Ticket subject is visible");
        assert.ok(ticketDetail.ticketSource, "Ticket source is visible");
        assert.ok(ticketDetail.ticketRequester, "Ticket requester is visible");
    });

    test('should validate requester cell wrapper exists if it has view contacts previlege', async function (assert) {
        let currentUserPrivilege = {
            privileges: ["view_contacts"]
        };
        stubCurrentUser(currentUserPrivilege);
        const mockTicket = await this.store.findRecord('ticket', 17);
        this.model = mockTicket;
        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        this.requesterURL = `/users/${this.model.requesterId}`;
        let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);

        await renderSubjectComponent();

        await render(hbs`<ModuleItilCommon::EmberTableComponents::RequesterCell
                        @row            =   {{this.model}}
                        @hasHoverTarget =   {{true}} 
                        @field          =	"requester"
                        @fieldId        =	"requesterId"
                        @options		=   {{hash module='ticket'}}>
                        <a href={{this.requesterURL}} class="requester-name link" target="_blank" rel="noopener noreferrer" data-test-id="requester-name"> {{this.model.requester.name}} </a> 
                    </ModuleItilCommon::EmberTableComponents::RequesterCell>`);
        assert.ok(ticketDetail.requesterCellWrapperExists, 'Requester cell wrapper exists');
    });

		test('MSP_ENV: should validate requester cell wrapper exists if it has view contacts previlege', async function (assert) {
			let currentUserPrivilege = {
					privileges: ["view_contacts"]
			};
			stubCurrentUser(currentUserPrivilege);
			stubCurrentAccount({ msp: true });
			const mockTicket = await this.store.findRecord('ticket', 17);
			this.model = mockTicket;
			this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
			this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
			this.requesterURL = `/users/${this.model.requesterId}`;
			let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
			class MockService extends Service {
					ticketSourceFieldValuesMap = sourceMap;
			}

			this.owner.unregister('service:moduleFields');
			this.owner.register('service:moduleFields', MockService);

			await renderSubjectComponent();

			await render(hbs`<ModuleItilCommon::EmberTableComponents::RequesterCell
											@row            =   {{this.model}}
											@hasHoverTarget =   {{true}} 
											@field          =	"requester"
											@fieldId        =	"requesterId"
											@options		=   {{hash module='ticket'}}>
											<a href={{this.requesterURL}} class="requester-name link" target="_blank" rel="noopener noreferrer" data-test-id="requester-name"> {{this.model.requester.name}} </a> 
									</ModuleItilCommon::EmberTableComponents::RequesterCell>`);
			assert.ok(ticketDetail.requesterCellWrapperExists, 'Requester cell wrapper exists');
	  });

    test('should validate requester span wrapper exists if it does not have view contacts privilege', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 17);
        this.model = mockTicket;
        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        this.requesterURL = `/users/${this.model.requesterId}`;
        let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);

        await renderSubjectComponent();

        assert.ok(ticketDetail.requesterSpanWrapperExists, 'Requester Spam wrapper exists');
    });

    test('should show SR icon and "Requested for" value for Service requests', async function (assert) {
        let currentUserPrivilege = {
            privileges: ["view_contacts"]
        };
        stubCurrentUser(currentUserPrivilege);
        const mockTicket = await this.store.findRecord('ticket', 16);
        this.model = mockTicket;
        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);

        await renderSubjectComponent();

        assert.ok(ticketDetail.SRIconVisible, 'SR Icon is visible');
        assert.notOk(ticketDetail.INCIconVisible, 'Incident Icon is not visible');

        if (this.model.requester.vipUser) {
            assert.ok(ticketDetail.requesterVIPBadge, 'Requester VIP icon is visible');
        } else {
            assert.notOk(ticketDetail.requesterVIPBadge, 'Requester VIP icon is not visible');
        }

        assert.ok(ticketDetail.ticketRequestedForContainer, "Requested for is visible");

        if (this.model.requesterId === this.model.requestedForId) {
            assert.equal(ticketDetail.ticketRequestedForName, 'Self', 'Requested for name is Self');
        } else {
            assert.notEqual(ticketDetail.ticketRequestedForName, 'Self', 'Requested for name is not Self');
        }

        if (this.model.requestedFor.vipUser) {
            assert.ok(ticketDetail.requesterForVIPBadge, 'Requested for VIP icon is visible');
        } else {
            assert.notOk(ticketDetail.requesterForVIPBadge, 'Requested for VIP icon is not visible');
        }
    });

    test('Show restore spam button for spam ticket', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 19);
        this.model = mockTicket;
        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);

        await renderSubjectComponent();

        assert.ok(ticketDetail.restoreSpamBadge, 'Unspam button is visible');
        assert.ok(ticketDetail.ticketIconDisabled, 'Ticket icon garyed for Spammed ticket');

        await ticketDetail.restoreSpamBtnClick();
        const mockTicketData = {
            ...mockTicket,
            spam: false
        }

        this.set('model', mockTicketData);
        assert.notOk(ticketDetail.restoreSpamBadge, 'Unspam button is not visible');
        assert.notOk(ticketDetail.ticketIconDisabled, 'Ticket icon grey removed for restored ticket');
    });

    test('Show restore delete button for delete ticket', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 18);
        this.model = mockTicket;
        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);

        await renderSubjectComponent();

        assert.ok(ticketDetail.restoreDeleteBadge, 'Restore delete button is visible');
        assert.ok(ticketDetail.ticketIconDisabled, 'Ticket icon garyed for Deleted ticket');

        await ticketDetail.restoreDeleteBtnClick();
        const mockTicketData = {
            ...mockTicket,
            deleted: false
        }

        this.set('model', mockTicketData);
        assert.notOk(ticketDetail.restoreDeleteBadge, 'Restore delete button is not visible');
        assert.notOk(ticketDetail.ticketIconDisabled, 'Ticket icon gray removed for restored ticket');
    });

    test('Show disabled delete button for child if parent is deleted for service request type', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 31);
        this.set('model', mockTicket);
        const parentMockTicket = await this.store.findRecord('ticket', 18);
        this.set('parentTicketDetails', parentMockTicket);
        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);

        await renderSubjectComponent();
        assert.ok(ticketDetail.disabledDeleteButtonExists, 'Disabled delete button exists');
    });

    test('Show disabled spam button for child if parent is spammed for service request type', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 33);
        this.set('model', mockTicket);
        const parentMockTicket = await this.store.findRecord('ticket', 19);
        this.set('parentTicketDetails', parentMockTicket);
        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        let sourceMap = new Map([[1, "Email"],[2, "Portal"], [3, "Phone"],[4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);

        await renderSubjectComponent();
        assert.ok(ticketDetail.disabledSpamButtonExists, 'Disabled spam button exists');
    });

    test('Should show Skill Badge, when skill is present in ticket data', async function (assert) {
        assert.expect(2);
        const mockTicket = await this.store.findRecord('ticket', 10);
        this.set('model', mockTicket);

        this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
        this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
        this.requesterURL = `/users/${this.model.requesterId}`;
        let sourceMap = new Map([[1, "Email"], [2, "Portal"], [3, "Phone"], [4, "Chat"], [5, "Feedback Widget"]]);
        class MockService extends Service {
            ticketSourceFieldValuesMap = sourceMap;
        }
        class MockFreddyFeedbackService extends Service {
            fetchFeedback() {
                return Promise.resolve([]);
            }
        }

        this.owner.unregister('service:moduleFields');
        this.owner.register('service:moduleFields', MockService);
        this.owner.unregister('service:freddy/freddy-feedback');
        this.owner.register('service:freddy/freddy-feedback', MockFreddyFeedbackService);

        await renderSubjectComponent();
        assert.ok(ticketDetail.skillsBadge, 'Skill badge is visible');

        // Hover over skill badge to trigger feedback popover
        await ticketDetail.skillsBadgeHover();
        await new Promise((resolve) => setTimeout(resolve, 100));
        await settled();

        // Assert feedback popover is visible on hover
        assert.ok(ticketDetail.feedbackPopover, 'Feedback popover is visible on skill badge hover');
    });

    module('displayPortalSourceText (multi-portal source_portal_name)', function () {
        const sourceMap = new Map([[1, 'Email'], [2, 'Portal'], [3, 'Phone'], [4, 'Chat'], [5, 'Feedback Widget']]);

        /** Merge attrs without client set('source') — ticket.currentSource uses changedAttributes()[0] while dirty, so UI would keep the old source. */
        function mergeTicket17FromServer(store, attrs) {
            store.pushPayload({ ticket: Object.assign({ id: 17 }, attrs) });
            return store.peekRecord('ticket', 17);
        }

        test('shows portal name when source is Portal and sourcePortalName is set', async function (assert) {
            assert.expect(2);
            await this.store.findRecord('ticket', 17);
            const mockTicket = mergeTicket17FromServer(this.store, { source: 2, source_portal_name: 'share-tdf' });
            this.model = mockTicket;
            this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
            this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
            class MockService extends Service {
                ticketSourceFieldValuesMap = sourceMap;
            }
            this.owner.unregister('service:moduleFields');
            this.owner.register('service:moduleFields', MockService);

            await renderSubjectComponent();

            assert.ok(ticketDetail.ticketSource, 'Ticket source is visible');
            assert.ok(
                ticketDetail.ticketSourceText.includes(' : share-tdf'),
                'Source line shows portal name (Portal : share-tdf) when sourcePortalName is set'
            );
        });

        test('does not show portal name when source is Portal but sourcePortalName is not set', async function (assert) {
            assert.expect(3);
            await this.store.findRecord('ticket', 17);
            const mockTicket = mergeTicket17FromServer(this.store, { source: 2, source_portal_name: null });
            this.model = mockTicket;
            this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
            this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
            class MockService extends Service {
                ticketSourceFieldValuesMap = sourceMap;
            }
            this.owner.unregister('service:moduleFields');
            this.owner.register('service:moduleFields', MockService);

            await renderSubjectComponent();

            assert.ok(ticketDetail.ticketSource, 'Ticket source is visible');
            assert.ok(ticketDetail.ticketSourceText.includes('Portal'), 'Source line shows Portal');
            assert.notOk(ticketDetail.ticketSourceText.includes(' : share-tdf'), 'No portal name when sourcePortalName not set');
        });

        test('does not show portal name when source is not Portal (e.g. Email)', async function (assert) {
            assert.expect(3);
            await this.store.findRecord('ticket', 17);
            const mockTicket = mergeTicket17FromServer(this.store, { source: 1 });
            this.model = mockTicket;
            this.iconName = TICKET_TYPE_MAPPING[this.model.type]?.icon;
            this.ticketSourceMapping = TICKET_SOURCE_MAPPING;
            class MockService extends Service {
                ticketSourceFieldValuesMap = sourceMap;
            }
            this.owner.unregister('service:moduleFields');
            this.owner.register('service:moduleFields', MockService);

            await renderSubjectComponent();

            assert.ok(ticketDetail.ticketSource, 'Ticket source is visible');
            assert.ok(ticketDetail.ticketSourceText.includes('Email'), 'Source line shows Email');
            assert.notOk(
                ticketDetail.ticketSourceText.includes(' : share-tdf'),
                'No portal name suffix when source is not Portal'
            );
        });
    });
});