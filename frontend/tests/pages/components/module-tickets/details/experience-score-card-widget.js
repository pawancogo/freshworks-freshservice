import { attribute, create, isVisible } from 'ember-cli-page-object';

export default create({
	scope: '[data-test-id="experience-score-card-widget"]',

	isVisible: isVisible(),

	layoutWrap: {
		scope: '.experience-score-card-wrap.mr16.mb8',
		isVisible: isVisible(),
		scrollTargetId: attribute('id'),
	},

	stubRenderReact: {
		scope: '[data-test-id="stub-render-react-component"]',
		isVisible: isVisible(),
		entityId: attribute('data-prop-entity-id'),
		archived: attribute('data-prop-archived'),
	},
});
