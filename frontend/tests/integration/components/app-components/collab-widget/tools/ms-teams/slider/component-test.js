import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import slider from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/slider';
import { selectChoose } from 'ember-power-select/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { aggregatedList } from 'freshservice/mirage/fixtures/ms-teams-collaboration';
import { A } from '@ember/array';

module('Integration | Component | AppComponents | CollabWidget | Tools | MSTeams | Slider', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);


	hooks.beforeEach(async function (assert) {
		this.closeModal = function() {
			assert.ok("close modal called")
		}
	});

	test('Shows loader when auth info is loading', async function (assert) {
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::Slider
						@isVisible={{true}}
						@isAuthInfoLoading={{true}}
						@closeModal={{this.closeModal}}
					/>`
		);
		assert.true(slider.loader);
	});

	test('Shows error when authentication is pending', async function (assert) {
		assert.expect(2);
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::Slider
						@isVisible={{true}}
						@isAuthRequired={{true}}
						@closeModal={{this.closeModal}}
					/>`
		);
		assert.true(slider.authError, "Shows error message when user is not authenticated");
		//checks if cancel button click calls the close model callback
		await slider.cancelAuthClick();
	});

	test('Shows loader when form is submitting', async function (assert) {
		this.server.get('api/_/collaboration/threads', aggregatedList, 200)

		this.collabList = A([]);

		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::Slider
						@isVisible={{true}}
						@isAuthInfoLoading={{false}}
						@isAuthRequired={{false}}
						@closeModal={{this.closeModal}}
						@collabList={{this.collabList}}
					/>`
		);
		await selectChoose(slider.teamSelector, 'Quality Assurance');
		await selectChoose(slider.channelSelector, 'General');
		slider.submitButtonClick();
		await waitFor(slider.loaderSelector);
		assert.true(slider.loader, 'Loader element is shown when form is clicked');
	});

	test('Collapses all panels when selected panel header is clicked', async function (assert) {
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::Slider
						@isVisible={{true}}
						@isAuthInfoLoading={{false}}
						@isAuthRequired={{false}}
						@closeModal={{this.closeModal}}
						@channelCreateEnabled={{true}}
					/>`
		);
		await assert.true(slider.exstingChannelForm, 'Panel 1 is expanded');
		await assert.false(slider.newChannelForm, 'Panel 2 is collapsed');
		//Triggers panel 1 click
		await slider.existingChannelFormHeaderClick();
		await assert.false(slider.exstingChannelForm, 'Panel 1 is collapsed');
	});

	test('Shows only one panel in expanded state', async function (assert) {
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::Slider
						@isVisible={{true}}
						@isAuthInfoLoading={{false}}
						@isAuthRequired={{false}}
						@closeModal={{this.closeModal}}
						@channelCreateEnabled={{true}}
					/>`
		);
		await assert.true(slider.exstingChannelForm, 'Panel 1 is expanded');
		await assert.false(slider.newChannelForm, 'Panel 2 is collapsed');
		//Triggers panel 2 click
		await slider.newChannelFormHeaderClick();
		await assert.false(slider.exstingChannelForm, 'Panel 1 is collapsed');
		await assert.true(slider.newChannelForm, 'Panel 2 is expanded');
	});

	test('Show Meet Now Button in Slider', async function (assert) {
		stubCurrentAccount({
			subscription: {
				subscription_plan: 'Enterprise',
			}
		});
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::Slider
						@isVisible={{true}}
						@isAuthInfoLoading={{false}}
						@isAuthRequired={{false}}
						@closeModal={{this.closeModal}}
					/>`
		);

		await assert.ok(slider.panelHeaderList.findOneBy('header', this.intl.t('fs.collaborate.collab_widget.meeting.heading')));
		await assert.ok(slider.panelHeaderList.findOneBy('subheading', this.intl.t('fs.collaborate.collab_widget.meeting.subheading')));
	})

	test('Shows New Channel Collab when create channel enabled', async function (assert) {
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::Slider
						@isVisible={{true}}
						@isAuthInfoLoading={{false}}
						@isAuthRequired={{false}}
						@closeModal={{this.closeModal}}
						@channelCreateEnabled={{true}}
					/>`
		);
		await slider.newChannelFormHeaderClick();
		await assert.true(slider.newChannelForm, 'New Channel Form is enabled');
	})

	test('Hide New Channel Collab when create channel disabled', async function (assert) {
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::Slider
						@isVisible={{true}}
						@isAuthInfoLoading={{false}}
						@isAuthRequired={{false}}
						@closeModal={{this.closeModal}}
						@channelCreateEnabled={{false}}
					/>`
		);
		await assert.false(slider.newChannelForm, 'New Channel Form is disabled');
	})
})
