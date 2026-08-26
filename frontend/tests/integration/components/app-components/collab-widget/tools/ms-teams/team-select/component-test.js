import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Service from "@ember/service";
import teamSelect from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/team-select';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

module('Integration | Component | AppComponents | CollabWidget | Tools | MSTeams | TeamSelect', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);


	hooks.beforeEach(async function () {
		this.newCollabFormModel = { team: null };
		this.closeModal = function() {}
		this.onTeamChange = function() {}
	});

	test('Shows error when team load fails', async function (assert) {
		let errorFlashSpy = spyFlashMessage('danger');
		this.server.get('api/_/collaboration/group-parents', {error: "error"}, 500);
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::TeamSelect
						@object               = {{this.newCollabFormModel}}
						@teamChangeCallback   = {{this.onTeamChange}}
						@closeModal           = {{this.closeModal}}
					/>`
		);
		assert.ok(await errorFlashSpy.calledOnce);
	});

	test('Shows servicebot error based on team status', async function (assert) {

		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::TeamSelect
						@object               = {{this.newCollabFormModel}}
						@teamChangeCallback   = {{this.onTeamChange}}
						@closeModal           = {{this.closeModal}}
					/>`
			);
		await selectChoose(teamSelect.teamSelector, 'Product Management');
		assert.true(teamSelect.servicebotError, 'Shows servicebot error when servicebot not present');
		await selectChoose(teamSelect.teamSelector, 'Quality Assurance');
		assert.false(teamSelect.servicebotError, 'Hides servicebot error when servicebot is present');
	});

	test('Shows loading state when teams are loading', async function (assert) {
		this.owner.register(
			"service:collaboration",
			Service.extend({
				getGroupParents() {
					return new Promise(() => {})  
				},
			})
		);
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::TeamSelect
						@object               = {{this.newCollabFormModel}}
						@teamChangeCallback   = {{this.onTeamChange}}
						@collaboration        = {{this.ser}}
						@closeModal           = {{this.closeModal}}
					/>`
			);
		await teamSelect.teamSelectTriggerClick()
		assert.true(teamSelect.teamSelectLoader);
	});
})