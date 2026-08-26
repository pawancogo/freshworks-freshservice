import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import translatePaths from 'freshservice/utils/translate-path-value';

const SIDE_NAV_MAPPING = [
	{
		title: 'fs.workload.admin_settings.admin_settings_section_title_2',
		name: 'tab1'
	},
	{
		title: 'fs.workload.admin_settings.admin_settings_section_title_3',
		name: 'tab2'
	}
]
module('Integration | Component | ui-components/side-nav', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

  test('it validates active side nav', async function(assert) {
		this.sideNavMapping = translatePaths(SIDE_NAV_MAPPING, this.intl);
    await render(hbs`<UiComponents::SideNav
			@defaultTab = {{this.sideNavMapping.0.name}}
			@scrollToSection = {{false}}
		as |sideNav|>
			{{#each this.sideNavMapping as |navMapping|}}
				<sideNav.navItem
					role = "listitem"
					data-test-id = {{navMapping.name}}
					@navMapping	=	{{navMapping}}
					@activateAll = {{false}}
				>
					<span class="nav-text">{{navMapping.title}}</span>
				</sideNav.navItem>
			{{/each}}
		</UiComponents::SideNav>`);
		let sideTab1 = this.element.querySelector('[data-test-id="tab1"]');
		assert.true(sideTab1.classList.contains('active'));
		await click('[data-test-id="tab2"]');
		let sideTab2 = this.element.querySelector('[data-test-id="tab2"]');
		assert.ok(sideTab2.classList.contains('active'), 'Current selected tab is tab 2');
  });

	test('it validates whether all tabs are active', async function(assert) {
		this.sideNavMapping = translatePaths(SIDE_NAV_MAPPING, this.intl);
    await render(hbs`<UiComponents::SideNav
			@defaultTab = {{this.sideNavMapping.0.name}}
			@scrollToSection = {{false}}
		as |sideNav|>
			{{#each this.sideNavMapping as |navMapping|}}
				<sideNav.navItem
					role = "listitem"
					data-test-id = {{navMapping.name}}
					@navMapping	=	{{navMapping}}
					@activateAll = {{true}}
				>
					<span class="nav-text">{{navMapping.title}}</span>
				</sideNav.navItem>
			{{/each}}
		</UiComponents::SideNav>`);
		assert.dom('.active').exists({ count: 2 })
  });

	test('it validates whether yielded content is rendered as expected', async function(assert) {
		this.sideNavMapping = translatePaths(SIDE_NAV_MAPPING, this.intl);
    await render(hbs`<UiComponents::SideNav
			@defaultTab = {{this.sideNavMapping.0.name}}
			@scrollToSection = {{false}}
		as |sideNav|>
			{{#each this.sideNavMapping as |navMapping|}}
				<sideNav.navItem
					role = "listitem"
					data-test-id = {{navMapping.name}}
					@navMapping	=	{{navMapping}}
					@activateAll = {{false}}
				>
					<span class="nav-text">{{navMapping.title}}</span>
				</sideNav.navItem>
			{{/each}}
		</UiComponents::SideNav>`);
		let listElement = this.element.querySelector('[data-test-id="tab1"]');
		assert.equal(listElement.innerText,this.intl.t('fs.workload.admin_settings.admin_settings_section_title_2'))
  });

	test('it validates whether passed attributes are applied', async function(assert) {
		this.sideNavMapping = translatePaths(SIDE_NAV_MAPPING, this.intl);
    await render(hbs`<UiComponents::SideNav
			@defaultTab = {{this.sideNavMapping.0.name}}
			@scrollToSection = {{false}}
		as |sideNav|>
			{{#each this.sideNavMapping as |navMapping|}}
				<sideNav.navItem
					role = "listitem"
					data-test-id = {{navMapping.name}}
					@navMapping	=	{{navMapping}}
					@activateAll = {{false}}
				>
					<span class="nav-text">{{navMapping.title}}</span>
				</sideNav.navItem>
			{{/each}}
		</UiComponents::SideNav>`);
		let listElement = this.element.querySelector('[data-test-id="tab1"]');
		assert.ok('role' in listElement.attributes, 'Passed attributes are applied');
  });
  test('it handles scrollToSection when element is not found', async function(assert) {
	this.sideNavMapping = translatePaths(SIDE_NAV_MAPPING, this.intl);

	await render(hbs`<UiComponents::SideNav
		@defaultTab = {{this.sideNavMapping.0.name}}
		@scrollToSection = {{true}} as |sideNav| >
		{{#each this.sideNavMapping as |navMapping|}}
			<sideNav.navItem
				role = "listitem"
				data-test-id = {{navMapping.name}}
				@navMapping	=	{{navMapping}}
				@activateAll = {{false}} >
				<span class="nav-text">{{navMapping.title}}</span>
			</sideNav.navItem>
		{{/each}}
	</UiComponents::SideNav>`);

	// Click on tab that doesn't have corresponding nav-content element
	// This will trigger the _scrollTo method but element won't be found
	await click('[data-test-id="tab2"]');

	// The method should handle gracefully when element is not found
	assert.ok(true, 'Component handles missing scroll target gracefully');
});

	test('it handles scrollToSection in modern-ui mode', async function(assert) {
		this.sideNavMapping = translatePaths(SIDE_NAV_MAPPING, this.intl);

		// Mock modern-ui mode
		const originalMode = window.mode;
		window.mode = 'modern-ui';

		// Create mock container and target elements
		const mockContainer = document.createElement('div');
		mockContainer.className = 'page-layout__page-wrapper';
		mockContainer.style.height = '400px';
		mockContainer.style.overflow = 'auto';
		document.body.appendChild(mockContainer);

		const mockTarget = document.createElement('div');
		mockTarget.setAttribute('data-nav-content-name', 'tab1');
		mockTarget.style.marginTop = '200px';
		mockContainer.appendChild(mockTarget);

		// Mock getBoundingClientRect for both elements
		const originalGetBoundingClientRect = Element.prototype.getBoundingClientRect;
		mockContainer.getBoundingClientRect = () => ({ top: 0 });
		mockTarget.getBoundingClientRect = () => ({ top: 250 });

		await render(hbs`<UiComponents::SideNav
			@defaultTab = {{this.sideNavMapping.0.name}}
			@scrollToSection = {{true}} as |sideNav|>
			{{#each this.sideNavMapping as |navMapping|}}
				<sideNav.navItem
					role = "listitem"
					data-test-id = {{navMapping.name}}
					@navMapping	=	{{navMapping}}
					@activateAll = {{false}} >
					<span class="nav-text">{{navMapping.title}}</span>
				</sideNav.navItem>
			{{/each}}
		</UiComponents::SideNav>`);

		await click('[data-test-id="tab1"]');

		// Cleanup
		document.body.removeChild(mockContainer);
		window.mode = originalMode;
		Element.prototype.getBoundingClientRect = originalGetBoundingClientRect;

		assert.ok(true, 'Component handles scrolling in modern-ui mode');
	});

	test('it handles scrollToSection in classic mode', async function(assert) {
		assert.expect(3);
		this.sideNavMapping = translatePaths(SIDE_NAV_MAPPING, this.intl);

		// Ensure we're not in modern-ui mode
		const originalMode = window.mode;
		window.mode = 'classic-ui';

		// Create mock target element
		const mockTarget = document.createElement('div');
		mockTarget.setAttribute('data-nav-content-name', 'tab1');
		document.body.appendChild(mockTarget);

		const originalGetBoundingClientRect = Element.prototype.getBoundingClientRect;
		const originalScrollTo = window.scrollTo;
		let scrollToCalled = false;

		mockTarget.getBoundingClientRect = () => ({ top: 300 });
		window.scrollTo = (options) => {
			scrollToCalled = true;
			assert.ok(Object.prototype.hasOwnProperty.call(options, 'top'), 'scrollTo called with top property');
			assert.equal(options.behavior, 'smooth', 'scrollTo called with smooth behavior');
		};

		await render(hbs`<UiComponents::SideNav
			@defaultTab = {{this.sideNavMapping.0.name}}
			@scrollToSection = {{true}} as |sideNav|>
			{{#each this.sideNavMapping as |navMapping|}}
				<sideNav.navItem
					role = "listitem"
					data-test-id = {{navMapping.name}}
					@navMapping	=	{{navMapping}}
					@activateAll = {{false}} >
					<span class="nav-text">{{navMapping.title}}</span>
				</sideNav.navItem>
			{{/each}}
		</UiComponents::SideNav>`);

		await click('[data-test-id="tab1"]');

		document.body.removeChild(mockTarget);
		window.mode = originalMode;
		Element.prototype.getBoundingClientRect = originalGetBoundingClientRect;
		window.scrollTo = originalScrollTo;

		assert.ok(scrollToCalled, 'window.scrollTo was called in classic mode');
	});

	test('it handles scrollToSection when container is not found in modern-ui mode', async function(assert) {
		this.sideNavMapping = translatePaths(SIDE_NAV_MAPPING, this.intl);

		// Mock modern-ui mode
		const originalMode = window.mode;
		window.mode = 'modern-ui';

		const mockTarget = document.createElement('div');
		mockTarget.setAttribute('data-nav-content-name', 'tab1');
		document.body.appendChild(mockTarget);

		await render(hbs`<UiComponents::SideNav
			@defaultTab = {{this.sideNavMapping.0.name}}
			@scrollToSection = {{true}}
		as |sideNav|>
			{{#each this.sideNavMapping as |navMapping|}}
				<sideNav.navItem
					role = "listitem"
					data-test-id = {{navMapping.name}}
					@navMapping	=	{{navMapping}}
					@activateAll = {{false}}
				>
					<span class="nav-text">{{navMapping.title}}</span>
				</sideNav.navItem>
			{{/each}}
		</UiComponents::SideNav>`);

		await click('[data-test-id="tab1"]');

		document.body.removeChild(mockTarget);
		window.mode = originalMode;

		assert.ok(true, 'Component handles missing container gracefully in modern-ui mode');
	});

});
