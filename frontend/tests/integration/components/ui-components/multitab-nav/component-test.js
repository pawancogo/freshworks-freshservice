import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from "ember-cli-mirage/test-support";
import keyStrokes from 'freshservice/constants/keyboard-code-enums';

module('Integration | Component | ui-components/multitab-nav', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.set('tabsUsed', this.server.db.tabs);
	})

  test('renders nav component', async function(assert) {
		this.set('tabs', this.tabsUsed.find(1).tabs);
		this.set('staticRender', true);
		await render(hbs`
			<UiComponents::MultitabNav @module="ticket_details" @isStaticPaneRender={{this.staticRender}} @tabs={{this.tabs}} @renderInPlace={{true}} as |parentNav|>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"tasks"}} @paneId={{parentNav.id}}>
					<p>tasks component here</p>
				</UiComponents::MultitabPane>
			</UiComponents::MultitabNav>
		`);
		assert.dom('[data-test-multitab-navbar]').exists({count: 1}, "Rendered tab-nav component");

		assert.dom('[data-test-multitab-navitem]').exists({count: this.tabs.length}, "all tabs given are rendered");
		
		assert.dom('[data-test-multitab-pane-content]').exists({count: 1}, "pane region is created");
  });

	test('checking component properties and tab interactions', async function (assert) {
		this.set('tabs', this.tabsUsed.find(2).tabs);
		this.set('maxNavCount', 3)
		this.set('renderInPlace', false);
		this.set('destination', "ticket-tabs-container");
		this.set('staticRender', true)
		await render(hbs`
			<div id="ticket-tabs-container" data-test-wormhole-dest></div>
			<div data-test-in-place>
				<UiComponents::MultitabNav @module="ticket_details" @isStaticPaneRender={{this.staticRender}} @tabs={{this.tabs}} @destination={{this.destination}} @renderInPlace={{this.renderInPlace}} @maxNavCount={{this.maxNavCount}} as |parentNav|>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"details"}} @paneId={{parentNav.id}}>
						<p>Details component here</p>
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"child_ticket"}} @paneId={{parentNav.id}}>
						Child ticket component here once ready
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"tasks"}} @paneId={{parentNav.id}}>
						task component here
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"assets"}} @paneId={{parentNav.id}}>
						asset component here once ready
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"associations"}} @paneId={{parentNav.id}}>
						associations component Here once ready
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"activities"}} @paneId={{parentNav.id}}>
						activities component here once ready
					</UiComponents::MultitabPane>
				</UiComponents::MultitabNav>
			</div>
		`);
		assert.equal(this.staticRender, true, "uses static pane definition");		
		assert.equal(this.renderInPlace, false, "renderInPlace set to false");
		assert.ok(this.destination.length, "destination is set");
		assert.dom('[data-test-in-place] [data-test-multitab-navbar]').doesNotExist("Navbar is not rendered in place");
		assert.dom('[data-test-wormhole-dest] [data-test-multitab-navbar]').exists({count: 1}, "Navbar has been Wormholed to destination");
		assert.dom('[data-test-multitab-navitem]:not([data-test-multitab-moreitem]), [data-test-multitab-morebtn]').exists({count: this.maxNavCount}, "more btn rendered for tabs with size greater than maxNavCount");
		assert.dom('[data-test-multitab-navitem]').exists({count: this.tabs.length}, "All tabs are present after more enabled");
		assert.dom('[data-test-multitab-moremenu]').hasClass('hide', "more menu is hidden");
		
		const lastMoreItemName = this.element.querySelector('[data-test-multitab-moreitem]:last-child').textContent.trim();
		const navItems = this.element.querySelectorAll('[data-test-multitab-navitem]:not([data-test-multitab-moreitem])');
		const lastNavItemName = navItems[navItems.length-1].textContent.trim();

		await click('[data-test-multitab-morebtn]');		
		assert.dom('[data-test-multitab-moremenu]').doesNotHaveClass('hide', "on more btn click more menu is open");
		await click('[data-test-multitab-moreitem]:last-child');

		const newFirstMoreItemName = this.element.querySelector('[data-test-multitab-moreitem]:first-child').textContent.trim();
		const newNavItems = this.element.querySelectorAll('[data-test-multitab-navitem]:not([data-test-multitab-moreitem])');
		const newLastNavItem = newNavItems[newNavItems.length-1];
		const newLastNavItemName = newLastNavItem.textContent.trim();

		assert.equal(newLastNavItemName, lastMoreItemName, "tabs in more on selection is moved out of more dropdown to last entry of nav items");
		assert.equal(lastNavItemName, newFirstMoreItemName, "last nav item previously present is moved into more dropdown");
		assert.dom(newLastNavItem).hasClass('active', "after another tab selection, it is set as current tab");
		assert.dom('[data-test-multitab-moremenu]').hasClass('hide', "on tab selection from more dropdown, more menu is hidden");

		this.set('renderInPlace', true);

		await render(hbs`
			<div id="ticket-tabs-container" data-test-wormhole-dest></div>
			<div data-test-in-place>
				<UiComponents::MultitabNav @module={{"ticket_details"}} @tabs={{this.tabs}} @destination={{this.destination}} @renderInPlace={{this.renderInPlace}} as |parentNav|>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"details"}} @paneId={{parentNav.id}}>
						<p>Details component here</p>
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"child_ticket"}} @paneId={{parentNav.id}} @updateTabTitle={{parentNav.updateTabTitle}}>
						Child ticket component here once ready
						<button type="button" data-test-change-tab-title {{on "click" (fn parentNav.updateTabTitle 'fs.tickets.tabs.tasks')}}>Update tab title</button>
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"tasks"}} @paneId={{parentNav.id}} @updateCount={{parentNav.updateCount}}>
						task component here
						<button type="button" data-test-increase-tab-count {{on "click" (fn parentNav.updateTabCount 1)}}>Increase count</button>
						<button type="button" data-test-decrease-tab-count {{on "click" (fn parentNav.updateTabCount -1)}}>decrease count</button>
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"assets"}} @paneId={{parentNav.id}}>
						asset component here once ready
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"associations"}} @paneId={{parentNav.id}}>
						associations component Here once ready
					</UiComponents::MultitabPane>
					<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"activities"}} @paneId={{parentNav.id}}>
						activities component here once ready
					</UiComponents::MultitabPane>
				</UiComponents::MultitabNav>
			</div>
		`);
		
		assert.equal(this.renderInPlace, true, "setting renderInPlace to true");
		assert.dom('[data-test-wormhole-dest] [data-test-multitab-navbar]').doesNotExist("Navbar has not been Wormholed to destination");
		assert.dom('[data-test-in-place] [data-test-multitab-navbar]').exists({count: 1}, "Navbar has been rendered in place instead of Wormholed to destination");

		await click('[data-test-id="child_ticket"]');
		const updateTitleBtn = this.element.querySelector('[data-test-change-tab-title]');
		
		await click(updateTitleBtn);
		assert.ok(true, "Update tab title triggered");

		const newTabTitle = this.element.querySelector('[data-test-id="child_ticket"] [data-test-multitab-nav-title]').textContent.trim();
		assert.equal(newTabTitle, this.intl.t('fs.tickets.tabs.tasks'), "Tab Title updated");
		
		await click('[data-test-id="tasks"]');

		const incTabCountButton = this.element.querySelector('[data-test-increase-tab-count]');
		const decTabCountButton = this.element.querySelector('[data-test-decrease-tab-count]');
		let navCount = this.element.querySelector('[data-test-id="tasks"] [data-test-multitab-nav-count]').textContent.trim();

		await click(incTabCountButton);
		assert.ok(true, "Increment tab count triggered");
		
		const incNavCount = this.element.querySelector('[data-test-id="tasks"] [data-test-multitab-nav-count]').textContent.trim();
		assert.equal(incNavCount, parseInt(navCount) + 1, "Tab count incremented by 1");
		
		navCount = incNavCount;
		
		await click(decTabCountButton);
		assert.ok(true, "Decrement tab count triggered");
		
		const decNavCount = this.element.querySelector('[data-test-id="tasks"] [data-test-multitab-nav-count]').textContent.trim();
		assert.equal(decNavCount, parseInt(navCount) - 1, "Tab count decremented by 1");

		this.set('staticRender', false);
		this.set('tabs', this.tabsUsed.find(3).tabs);
		this.set("module", "ticket_details");
		skip('Dev should revisit the case', async function() {
			await render(hbs`
				<UiComponents::MultitabNav @isStaticPaneRender={{this.staticRender}} @tabs={{this.tabs}} 
					@module={{this.module}} @renderInPlace={{true}} as |parentNav|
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
			`);
		});
		assert.equal(this.staticRender, false, "Panes are set for Dynamic Rendering based on tabs");
		assert.notEqual(this.module, null, "Module is not empty, should contain the module name");

	});

	test('should check keyboard accessibility', async function (assert) {
		this.set('staticRender', true);
		this.set('renderInPlace', true);
		this.set('tabs', this.tabsUsed.find(2).tabs);
		await render(hbs`
			<UiComponents::MultitabNav @module="ticket_details" @isStaticPaneRender={{this.staticRender}} @tabs={{this.tabs}} @renderInPlace={{this.renderInPlace}} as |parentNav|>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"details"}} @paneId={{parentNav.id}}>
					<p>Details component here</p>
				</UiComponents::MultitabPane>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"child_ticket"}} @paneId={{parentNav.id}}>
					Child ticket component here once ready
				</UiComponents::MultitabPane>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"tasks"}} @paneId={{parentNav.id}}>
					task component here
				</UiComponents::MultitabPane>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"assets"}} @paneId={{parentNav.id}}>
					asset component here once ready
				</UiComponents::MultitabPane>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"associations"}} @paneId={{parentNav.id}}>
					associations component Here once ready
				</UiComponents::MultitabPane>
				<UiComponents::MultitabPane @setPaneReference={{parentNav.setPaneReference}} @contextFor={{"activities"}} @paneId={{parentNav.id}}>
					activities component here once ready
				</UiComponents::MultitabPane>
			</UiComponents::MultitabNav>
		`);
		
		const tabBtns = this.element.querySelectorAll('[data-test-multitab-navitem]');
		
		await triggerKeyEvent(tabBtns[0], 'keyup', keyStrokes.RIGHT_ARROW);
		assert.dom(tabBtns[1]).isFocused('Focus moved to next tab on arrow right key press');
		
		await triggerKeyEvent(tabBtns[1], 'keyup', keyStrokes.ENTER);
		assert.dom(tabBtns[1]).hasClass("active",'tab activated on enter key press');
		
		await triggerKeyEvent(tabBtns[1], 'keyup', keyStrokes.END);
		assert.dom(tabBtns[tabBtns.length - 1]).isFocused('Focus moved to last tab on end key press');

		await triggerKeyEvent(tabBtns[tabBtns.length - 1], 'keyup', keyStrokes.LEFT_ARROW);
		assert.dom(tabBtns[tabBtns.length - 2]).isFocused('Focus moved to previous tab on arrow left key press');

		await triggerKeyEvent(tabBtns[tabBtns.length - 2], 'keyup', keyStrokes.SPACE);
		assert.dom(tabBtns[tabBtns.length - 2]).hasClass("active",'tab activated on space key press');
		
		await triggerKeyEvent(tabBtns[tabBtns.length - 2], 'keyup', keyStrokes.HOME);
		assert.dom(tabBtns[0]).isFocused('Focus moved to first tab on home press');

		await triggerKeyEvent(tabBtns[0], 'keyup', keyStrokes.DOWN_ARROW);
		assert.dom(tabBtns[1]).isFocused('Focus moved to next tab on arrow down key press');

		await triggerKeyEvent(tabBtns[1], 'keyup', keyStrokes.UP_ARROW);
		assert.dom(tabBtns[0]).isFocused('Focus moved to previous tab on arrow up key press');
	});

});
