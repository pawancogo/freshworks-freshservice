import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import slider from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/slider';
import { selectChoose } from 'ember-power-select/test-support';
import { aggregatedList } from 'freshservice/mirage/fixtures/ms-teams-collaboration';
import { A } from '@ember/array';

module('Integration | Component | AppComponents | CollabWidget | Tools | Slack | Slider', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function (assert) {
		this.closeModal = function() {
			assert.ok("close modal called")
		}
	});

	test('Collapses all panels when selected panel header is clicked', async function (assert) {
		await render(
			hbs`<AppComponents::CollabWidget::Tools::Slack::Slider
						@isVisible={{true}}
						@closeModal={{this.closeModal}}
					/>`
		);

		assert.true(slider.exstingChannelForm, 'Panel 1 is expanded');
		await slider.existingChannelFormHeaderClick();
		assert.false(slider.exstingChannelForm, 'Panel 1 is collapsed');
	});

	test('Shows loader when form is submitting', async function (assert) {
		this.server.get('api/_/collaboration/threads', aggregatedList, 200)

		this.collabList = A([])

		await render(
			hbs`<AppComponents::CollabWidget::Tools::Slack::Slider
						@isVisible={{true}}
						@closeModal={{this.closeModal}}
						@collabList={{this.collabList}}
					/>`
		);
		await selectChoose(slider.channelSelector, 'Announcements');
		slider.submitButtonClick();
		await waitFor(slider.loaderSelector);
		assert.true(slider.loader, 'Loader element is shown when form is clicked');
	});

})
