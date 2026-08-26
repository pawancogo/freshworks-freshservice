import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupTranslations } from "freshservice/tests/lib/intl";
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

module('Integration | Component | module-ams/list/table-components/acknowledged-by-cell', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	async function renderComponent() {
		await render(hbs`
			<ModuleAms::List::TableComponents::AcknowledgedByCell
				@value = {{this.acknowledgedBy}}
			/>
		`);
	}

	hooks.beforeEach(function () {
		stubCurrentUser(PLAY_GOD_USER);
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload({...agentGroups});
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
	});

  test('it renders', async function(assert) {
    // Set any properties with
		this.set('acknowledgedBy', '17');
		const agent = this.store.peekRecord('agent', this.acknowledgedBy);
    // Template block usage:
    await renderComponent();

		const avatarElement = this.element.querySelector('.avatar__icon');
		const agentName = this.element.querySelector('.requester-cell-name').innerText;
		assert.ok(avatarElement, 'Agent Avatar element exists');
    assert.equal(agentName, agent.displayName, 'Agent name is correct');
  });
});
