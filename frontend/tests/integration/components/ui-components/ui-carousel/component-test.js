import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import translatePaths from 'freshservice/utils/translate-path-value';

const tabMappings = [
	{
		heading: 'fs.workload.admin_settings.tab_heading_1',
		elementId: 'assigned-work-insight-container',
		tabClass: 'assigned-work-tab',
		carouselTitle: 'fs.workload.admin_settings.tab_heading_1',
		description: 'fs.workload.admin_settings.tab_description_1',
		illustration: '/a/assets/images/logos/workload_management/assigned_work.svg'
	},
	{
		heading: 'fs.workload.admin_settings.tab_heading_2',
		elementId: 'track-workload-insight-container',
		tabClass: 'track-workload-tab',
		carouselTitle: 'fs.workload.admin_settings.tab_heading_2',
		description: 'fs.workload.admin_settings.tab_description_2',
		illustration: '/a/assets/images/logos/workload_management/track_workload.svg'
	},
	{
		heading: 'fs.workload.admin_settings.tab_heading_3',
		elementId: 'balance-workload-insight-container',
		tabClass: 'balance-workload-tab',
		carouselTitle: 'fs.workload.admin_settings.tab_heading_3',
		description: 'fs.workload.admin_settings.tab_description_3',
		illustration: '/a/assets/images/logos/workload_management/balance_workload.svg'
	}
]

module('Integration | Component | ui-components/tabbed-carousel', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it renders ui carousel', async function (assert) {
		this.tabs = translatePaths(tabMappings, this.intl);
		await render(hbs`<UiComponents::TabbedCarousel @carouselScreenLength={{this.tabs.length}} @tabMappings={{this.tabs}} />`);
		assert.ok(true,'Ui Carousel rendered');
	});

	test('it renders ui carousel without allowCarousel functionality', async function (assert) {
		this.tabs = translatePaths(tabMappings, this.intl);
		await render(hbs`<UiComponents::TabbedCarousel @carouselScreenLength={{this.tabs.length}} @tabMappings={{this.tabs}}
  	@allowCarousel={{false}} />`);
		assert.equal(this.element.querySelector('[data-test-id="carousel-tab-prev"]').classList.contains('disabled'), true, ' Prev button disabled since carousel functionality is false');
	});

	test('it checks next button navigation in carousel', async function (assert) {
		this.tabs = translatePaths(tabMappings, this.intl);
		await render(hbs`<UiComponents::TabbedCarousel @carouselScreenLength={{this.tabs.length}} @tabMappings={{this.tabs}}
  	@allowCarousel={{false}} />`);
		let nextBtn = this.element.querySelector('.tab-navigation-next');
		await click(nextBtn);
		let trackWorkloadTab = this.element.querySelector('.track-workload-tab');
		assert.ok(trackWorkloadTab.classList.contains('active'), 'Current active tab is Track workload');
		nextBtn = this.element.querySelectorAll('.tab-navigation-next');
		nextBtn = nextBtn[nextBtn.length - 1];
		await click(nextBtn);
		let balanceWorkloadTab = this.element.querySelector('.balance-workload-tab');
		assert.ok(balanceWorkloadTab.classList.contains('active'), 'Current active tab is Balance workload');
		nextBtn = this.element.querySelectorAll('.tab-navigation-next');
		nextBtn = nextBtn[nextBtn.length - 1];
		await click(nextBtn);
		let assignedWorkTab = this.element.querySelector('.assigned-work-tab');
		assert.ok(assignedWorkTab.classList.contains('active'), 'Current active tab is Assigned work');
	});

	test('it checks prev button navigation in carousel', async function (assert) {
		this.tabs = translatePaths(tabMappings, this.intl);
		await render(hbs`<UiComponents::TabbedCarousel @carouselScreenLength={{this.tabs.length}} @tabMappings={{this.tabs}} />`);
		let prevBtn = this.element.querySelector('.tab-navigation-prev');
		await click(prevBtn);
		let balanceWorkloadTab = this.element.querySelector('.balance-workload-tab');
		assert.ok(balanceWorkloadTab.classList.contains('active'), 'Current active tab is Balance workload');
		prevBtn = this.element.querySelectorAll('.tab-navigation-prev');
		prevBtn = prevBtn[prevBtn.length - 1];
		await click(prevBtn);
		let trackWorkloadTab = this.element.querySelector('.track-workload-tab');
		assert.ok(trackWorkloadTab.classList.contains('active'), 'Current active tab is Track workload');
	});
});
