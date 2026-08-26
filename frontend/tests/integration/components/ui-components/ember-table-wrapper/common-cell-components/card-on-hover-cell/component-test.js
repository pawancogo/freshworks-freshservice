import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import CardOnHoverCell from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/card-on-hover-cell';
import cardOnHoverCell from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/card-on-hover-cell';

module(
	'Integration | Component | ui-components/ember-table-wrapper/common-cell-components/card-on-hover-cell',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			const sinon = getSinonContext();
			this.store = this.owner.lookup('service:store');
			let ticket = this.server.create('ticket', 'withPIR');
			const ticketModel = await this.store.findRecord('ticket', ticket.id);
			const adapterOptions = {
				ticketId: ticketModel.id,
			};
			const postIncidentReport = await this.store.findRecord(
				'post-incident-report',
				ticket.postIncidentReport.id,
				{ adapterOptions }
			);

			const fetchModelTaskSpy = sinon.spy();

			setProperties(this, {
				row: postIncidentReport,
				fetchModelTask: fetchModelTaskSpy,
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
        <UiComponents::EmberTableWrapper::CommonCellComponents::CardOnHoverCell
      @row={{this.row}}
      @fetchModelTask={{this.fetchModelTask}}
      @options={{hash module="post-incident-report"}}
    />
        `);
		}

		test('it renders the component', async function (assert) {
			await renderComponent();
			assert.ok(
				CardOnHoverCell.hoverCard.wrapper.isVisible,
				'Hover card wrapper rendered'
			);
		});

		test('it handles the mouse and focus events', async function (assert) {
			await renderComponent();
			await triggerEvent(
				CardOnHoverCell.hoverCard.wrapper.selector,
				'mouseenter'
			);
			assert.ok(
				CardOnHoverCell.hoverCard.content.isVisible,
				'Hover card content rendered'
			);

			await triggerEvent(
				CardOnHoverCell.hoverCard.wrapper.selector,
				'mouseleave'
			);
			assert.notOk(
				CardOnHoverCell.hoverCard.content.isVisible,
				'Hover card content removed'
			);

			await triggerEvent(
				CardOnHoverCell.hoverCard.wrapper.handleHoverCard,
				'focusin'
			);
			assert.ok(
				CardOnHoverCell.hoverCard.content.isVisible,
				'Hover card content rendered'
			);

			await triggerEvent(
				CardOnHoverCell.hoverCard.wrapper.handleHoverCard,
				'focusout'
			);
			assert.notOk(
				CardOnHoverCell.hoverCard.content.isVisible,
				'Hover card content rendered'
			);
		});

		test('it sets the positions for the tooltip', async function (assert) {
			stubCurrentUser({ isRtl: false });
			await renderComponent();
			await triggerEvent(
				CardOnHoverCell.hoverCard.wrapper.selector,
				'mouseenter'
			);
			let tooltip = document.querySelector(
				CardOnHoverCell.hoverCard.content.selector
			);
			let style = window.getComputedStyle(tooltip);
			assert.ok(style.left, 'Tooltip has a left position');
			assert.ok(style.top, 'Tooltip has a top position');

			stubCurrentUser({ isRtl: true });

			await renderComponent();
			await triggerEvent(
				CardOnHoverCell.hoverCard.wrapper.selector,
				'mouseenter'
			);
			tooltip = document.querySelector(
				CardOnHoverCell.hoverCard.content.selector
			);
			style = window.getComputedStyle(tooltip);
			assert.ok(style.left, 'Tooltip has a left position in RTL');
		});

		test('it handles multiple hover cards correctly', async function (assert) {
			await render(hbs`
        {{#each (array 1 2) as |id|}}
          <div data-test-id="wrapper-{{id}}">
            <UiComponents::EmberTableWrapper::CommonCellComponents::CardOnHoverCell
              @row={{this.row}}
              @fetchModelTask={{this.fetchModelTask}}
              @options={{hash module="post-incident-report"}}
            />
          </div>
        {{/each}}
      `);

			await triggerEvent(
				cardOnHoverCell.hoverCardsCollection.firstHoverCard.selector,
				'mouseenter'
			);
			assert.ok(
				cardOnHoverCell.hoverCardsCollection.firstHoverCard.cardContent
					.isVisible,
				'First hover card content rendered'
			);

			await triggerEvent(
				cardOnHoverCell.hoverCardsCollection.secondHoverCard.selector,
				'mouseenter'
			);
			assert.ok(
				cardOnHoverCell.hoverCardsCollection.secondHoverCard.cardContent
					.isVisible,
				'Second hover card content rendered'
			);
			// assert.notOk(
			// 	cardOnHoverCell.hoverCardsCollection.firstHoverCard.cardContent
			// 		.isVisible,
			// 	'First hover card content removed after hovering over second card'
			// );
		});
	}
);
