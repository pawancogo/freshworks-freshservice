import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render} from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import MajorIncident from 'freshservice/tests/pages/components/module-tickets/quick-actions-major-incident';

const TEST_ACCOUNT = {
	customTranslations: { "module_names": { "Incident": "Incident"}},
	features: ["major_incident"],
	majorIncidentEnabledWorkspaces: [8]
};

const STUB_PROMOTE_USER = {
  scoped_privileges: { 0: ["mi_promote"] }
}

const STUB_DEMOTE_USER = {
  scoped_privileges: { 0: ["mi_demote"] }
}

module('Integration | Component | module-tickets/details/quick-actions/major-incident', function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(async function () {
        stubCurrentUser();
        this.store = this.owner.lookup('service:store');
        this.server.loadFixtures("tickets");
        this.agentsGroups = this.owner.lookup('service:agentsGroups');
    });

    async function renderQuickActionsMajorIncident() {
        await render(hbs`<ModuleTickets::Details::QuickActions::MajorIncident
				@model = {{this.model}}
				@moduleConfig = {{@moduleConfig}}
				@refreshModel = {{@refreshModel}} />`
       );
      }

    test('Should render quick actions major incident button', async function (assert) {
        stubCurrentUser(STUB_PROMOTE_USER);
        await renderQuickActionsMajorIncident();
        assert.ok(MajorIncident.quickActionsMajorIncidentWrapperExists, 'Quick actions major incident wrapper exists');
        assert.ok(MajorIncident.promoteMajorIncidentButtonExists, 'Promote major incident button Exists')
    });

    test('Should open the promote confirmation popup box', async function (assert) {
      stubCurrentAccount(TEST_ACCOUNT);
      stubCurrentUser(STUB_PROMOTE_USER);
      const mockTicket = await this.store.findRecord('ticket', 17);
			mockTicket.workspaceId = 8;
      this.set('model', mockTicket);
      await renderQuickActionsMajorIncident();
      await MajorIncident.promoteMajorIncidentButtonExists();
      assert.equal(MajorIncident.promoteConfirmationText, this.intl.t('fs.tickets.details.quick_actions.major_incident.promote_incident'));
    });

    test('Should open the demote confirmation popup box', async function (assert) {
      stubCurrentAccount(TEST_ACCOUNT);
      stubCurrentUser(STUB_DEMOTE_USER);
      const mockTicket = await this.store.findRecord('ticket', 37);
			mockTicket.workspaceId = 8;
      this.set('model', mockTicket);
      await renderQuickActionsMajorIncident();
      await MajorIncident.demoteButtonExists();
      assert.equal(MajorIncident.demoteConfirmationText, this.intl.t('fs.tickets.details.quick_actions.major_incident.demote_incident'));
    });
});
