import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { render } from '@ember/test-helpers';
import { module, test } from 'qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRenderingTest } from 'ember-qunit';

module('Integration | Component | module-workloads/assignment-card/quick-assign', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function(){
		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload({
			agents: [{ id: 41, time_zone: 'Chennai', timeZone: 'Chennai' }]
		});
		this.store.pushPayload({
			changes: [{ id: 8, humanDisplayId: "CHN-8", agentId: 41, groupId: 81, time_zone: 'Chennai', timeZone: 'Chennai' }]
		});
	})

	test('it renders quick assign', async function (assert) {
		this.set('assignment', {
			entityName: 'change',
			humanDisplayId: "CHN-8",
			id: 8,
			displayId: 8,
			isEditable: true
		});
		this.set('didModelFetch', true);
		this.set('updateDidModelFetch', () => {

		})
		await render(hbs`<ModuleWorkloads::AssignmentCard::QuickAssign
			@assignment={{this.assignment}}
			@didModelFetch={{this.didModelFetch}}
			@updateDidModelFetch={{this.updateDidModelFetch}}
		/>`);
		assert.dom('.wlm-agent-edit').exists('quick assign trigger button exists');
	});
});
