import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { module, test } from 'qunit';

import page from 'freshservice/tests/pages/components/app-components/downvote-thankyou-banner';

module(
	'Integration | Component | app-components | downvote-thankyou-banner',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		test('Should render the downvote thankyou banner component', async function (assert) {
			await render(hbs`<AppComponents::DownvoteThankyouBanner @canShowFeedbackThankyouBanner = {{true}} />`);
			assert.ok(page.feedbackMessageBannerContainer.isVisible, 'Should show the dowvote thankyou banner container');
		});

  }
);
