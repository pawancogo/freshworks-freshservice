import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from "ember-cli-mirage/test-support";

module('Integration | Component | ui-components/multitab-pane', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function() {
			this.set('tabsUsed', this.server.db.tabs);
		})

	test('renders pane component', async function(assert) {
		this.set('tabs', this.tabsUsed.find(1).tabs);
		await render(hbs`
			<UiComponents::MultitabNav @isStaticPaneRender={{true}} @module={{"ticket_details"}} @tabs={{this.tabs}} @renderInPlace={{true}} as |parentNav|>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"tasks"}} @paneId={{parentNav.id}}  as |multitabPane|>
					tasks component here
					{{#if (not multitabPane.isLoadedInBackground)}}
						<span data-test-id="not-loaded-in-background"></span>
					{{/if}}
				</UiComponents::MultitabPane>
			</UiComponents::MultitabNav>
		`);

		assert.dom('[data-test-multitab-pane]').exists({count: this.tabs.length}, "Rendered tab-pane component");
		assert.dom('[data-test-multitab-pane]').hasText('tasks component here', "Yielded the right content inside pane");
		assert.dom('[data-test-id="not-loaded-in-background"]').exists('Tab will not be considered as background load by default');
	});

	test('should test switching panes', async function(assert) {
		this.set('tabs', this.tabsUsed.find(3).tabs);
		await render(hbs`
			<UiComponents::MultitabNav @isStaticPaneRender={{true}} @tabs={{this.tabs}} @renderInPlace={{true}} as |parentNav|>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"details"}} @paneId={{parentNav.id}}>
					Details component here
				</UiComponents::MultitabPane>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"associations"}} @paneId={{parentNav.id}}>
					association component here
				</UiComponents::MultitabPane>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"activities"}} @paneId={{parentNav.id}}>
					activities component here
				</UiComponents::MultitabPane>
			</UiComponents::MultitabNav>
		`);

		let currentActiveTab = this.element.querySelector(".active");
		let currentActivePaneId = `panel_${currentActiveTab.getAttribute('data-test-id')}`

		assert.dom(`[data-test-id="${currentActivePaneId}"]`).hasAnyText("active tab's pane content is loaded by default");

		const otherTab = this.element.querySelector("[data-test-multitab-navitem]:not(.active)");
		const otherTabPaneId = `panel_${otherTab.getAttribute('data-test-id')}`;

		assert.dom(`[data-test-id="${otherTabPaneId}"]`).hasNoText('other pane content is not loaded');

		await click(otherTab);
		const oldActivePaneId = currentActivePaneId;

		currentActiveTab = this.element.querySelector(".active");
		currentActivePaneId = `panel_${currentActiveTab.getAttribute('data-test-id')}`

		assert.dom(`[data-test-id="${currentActivePaneId}"]`).hasClass('selected', `on tab activation respective pane component is selected`);

		assert.dom(`[data-test-id="${currentActivePaneId}"]`).hasAnyText('on other tab activation its pane content is loaded');

		assert.dom(`[data-test-id="${oldActivePaneId}"]`).hasAnyText("activating new tab doesnt unload the old active pane content");

		assert.dom(`[data-test-id="${oldActivePaneId}"]`).doesNotHaveClass('selected',"activating new tab unselects the old active pane content");
	})

	skip("should test pane's iterable rendering", async function(assert) {
		this.set('tabs', this.tabsUsed.find(3).tabs);
		this.set('staticRender', false);
		this.set('module', "ticket_details");
		this.set('renderInPlace', true);
		await render(hbs`
			<UiComponents::MultitabNav @isStaticPaneRender={{this.staticRender}} @tabs={{this.tabs}}
				@module={{this.module}} @renderInPlace={{this.renderInPlace}} as |parentNav|
			>
				{{#each parentNav.tabs as |tab|}}
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{tab.name}} @paneId={{parentNav.id}}>
						{{#if tab.componentName}}
							{{component tab.componentName
								model = this.model
								updateTabCount = parentNav.updateTabCount
							}}
						{{/if}}
					</UiComponents::MultitabPane>
				{{/each}}
			</UiComponents::MultitabNav>
		`)
		assert.equal(this.staticRender, false, 'isStaticPaneRender is set to false');
		assert.dom('[data-test-multitab-pane]').exists({count: this.tabs.length}, "Rendered tab-pane's components iteratively");
	})
});
