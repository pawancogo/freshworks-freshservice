import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { aggregatedList } from 'freshservice/mirage/fixtures/slack-collaboration';
import showMoreList from 'freshservice/tests/pages/components/app-components/collab-widget/show-more-list';

module(
	'Integration | Component | AppComponents | CollabWidget | ShowMoreList',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		test('Should show 2 list by default and show all when show more button clicked', async function (assert) {
			this.setProperties({ list: aggregatedList.data.items });
			await render(
				hbs`
					<div id='view-more-collab-btn' />
					<AppComponents::CollabWidget::ShowMoreList @list={{this.list}} @displayCount={{2}} as |displayList|>
						{{#each displayList as |collab|}}
							<p class="display-item">{{collab.realmChannelName}}</p>
						{{/each}}
					</AppComponents::CollabWidget::ShowMoreList>`
			);

			assert.equal(showMoreList.displayItemCount, 2);

			await showMoreList.clickShowMoreBtn();

			assert.equal(showMoreList.displayItemCount, this.list.length);
		});
	}
);
