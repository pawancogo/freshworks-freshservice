import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setComponentTemplate } from '@ember/component';
import templateOnly from '@ember/component/template-only';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import page from 'freshservice/tests/pages/components/module-tickets/details/experience-score-card-widget';
import { EXPERIENCE_SCORE_CARD, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';

const RenderReactComponentStub = setComponentTemplate(
	hbs`<div
		data-test-id="stub-render-react-component"
		data-prop-entity-id="{{@props.entityId}}"
	/>`,
	templateOnly()
);

function stubEntityId() {
	const v = page.stubRenderReact.entityId;
	if (v === null || v === undefined || v === '') {
		return '';
	}
	return String(v);
}

module('Integration | Component | module-tickets/details/experience-score-card-widget', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		this.model = this.store.createRecord('ticket', {
			id: 1,
			displayId: '1',
			workspaceId: 8,
		});
		this.owner.register('component:render-react-component', RenderReactComponentStub);
	});

	hooks.afterEach(function () {
		this.owner.unregister('component:render-react-component');
	});

	test('renders shell and sidebar scroll target id', async function (assert) {
		await render(hbs`
			<ModuleTickets::Details::ExperienceScoreCardWidget @model={{this.model}} />
		`);

		const expectedWidgetId = WIDGET_ID_BY_NAME[EXPERIENCE_SCORE_CARD];

		assert.ok(page.isVisible);
		assert.ok(page.layoutWrap.isVisible);
		assert.strictEqual(page.layoutWrap.scrollTargetId, expectedWidgetId);
	});

	test('forwards ticket id as props.entityId to RenderReactComponent', async function (assert) {
		assert.expect(3);

		await render(hbs`<ModuleTickets::Details::ExperienceScoreCardWidget />`);
		assert.strictEqual(stubEntityId(), '', 'omits entityId when @model is omitted');

		await render(hbs`<ModuleTickets::Details::ExperienceScoreCardWidget @model={{null}} />`);
		assert.strictEqual(stubEntityId(), '', 'omits entityId when @model is null');

		this.model = this.store.createRecord('ticket', {
			id: 99,
			displayId: '99',
			workspaceId: 8,
		});
		await render(hbs`
			<ModuleTickets::Details::ExperienceScoreCardWidget @model={{this.model}} />
		`);
		assert.strictEqual(stubEntityId(), '99', 'passes ticket id as entityId');
	});
});
