import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import newInsightCard from 'freshservice/tests/pages/components/module-sam/new-insight-card';

const renderComponent = async () =>  await render(hbs`
	<AppComponents::OverviewListDisplayWidget
		@iconKey="software"
		@heading={{this.heading}}
		@handleCardTabButtonClicked={{this.handleCardTabButtonClicked}}
		@currentSelected={{this.currentSelected}}
		@carouselSize={{this.carouselSize}}
		@linkText={{this.linkText}}
		@handleFooterButtonClicked={{action (fn this.handleFooterButtonClicked this.type)}}
		@isLoading={{this.isLoading}}
		@isDisabled={{isDisabled}}> 
		Current Selected is {{this.currentSelected}}
	</AppComponents::OverviewListDisplayWidget>`
);

module('Integration | Component | app-components/overview-list-display-widget', function(hooks) {
  setupRenderingTest(hooks);

	hooks.beforeEach(function () {
		const handleCardTabButtonClicked = sinon.spy();
		const handleFooterButtonClicked = sinon.spy();
		this.setProperties({
			iconKey: 'software',
			heading: 'Discovery Status',
			currentSelected: 0,
			carouselSize: 3,
			type: 'discoveryStatus',
			linkText: 'Classify Software',
			isLoading: true,
			isDisabled: true,
			handleCardTabButtonClicked,
			handleFooterButtonClicked,
		});
	});

	test('it renders with passed args', async function(assert) {

		await renderComponent();

		await newInsightCard.triggerMouseover();

		assert.equal(newInsightCard.heading, this.heading);
		assert.true(newInsightCard.isBodyLoading);
		assert.equal(newInsightCard.footerButtonText, this.linkText);

		await newInsightCard.footerButtonClick();

		assert.true(this.handleFooterButtonClicked.calledOnce);
		assert.true(this.handleFooterButtonClicked.calledWith(this.type));

		assert.equal(newInsightCard.carouselCollection.length, this.carouselSize, 'Renders correct amount of buttons');
		assert.true(newInsightCard.carouselCollection.objectAt(this.currentSelected).hasSelected);

		this.set('currentSelected', 1);
		assert.true(newInsightCard.carouselCollection.objectAt(this.currentSelected).hasSelected);

		this.set('isLoading', false);
		assert.false(newInsightCard.isBodyLoading);
		assert.equal(newInsightCard.bodyText, `Current Selected is ${this.currentSelected}`);

		await newInsightCard.carouselCollection.objectAt(0).click();
		assert.true(this.handleCardTabButtonClicked.calledOnce);
		assert.true(this.handleCardTabButtonClicked.calledWith(0));
	});
});
