import { clickable, create, isVisible, collection, attribute, text } from "ember-cli-page-object";

export default create({
		emptyStateVisible: isVisible('[data-test-id="empty-states-container"]'),
		emptyStateIllustrationVisible: isVisible('[data-test-id="empty-states-module-img"]'),
		emptyStateHeaderText: text('[data-test-id="empty-states-title"]'),
		emptyStateDescText: text('[data-test-id="empty-states-desc"]'),
		cta: {
			buttonCTALink: attribute('href', '.button-wrapper .btn-primary'),
			cardCTA: collection('.cta-card', {
				itemScope: '.cta-card',
				item: {
					href: attribute('href'),
					click: clickable()
				},
				cardIconVisible: isVisible('.cta-icon'),
				cardTitleText: text('.cta-title'),
				cardDescText: text('.cta-desc')
			})
		},
		clickLoadSampleData: clickable('[data-test-id="empty-states-sample-data-cta"]')
});