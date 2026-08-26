import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import sinon from 'sinon';
import { render, click, findAll } from '@ember/test-helpers';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | ui-components/pagination', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	// 1.
	test('Should render pagination bar only when the total count is more than the perPage count', async function (assert) {
		const PAGINATION_BAR = '.pagination-wrapper .pagination-nav';

		this.set('count', 29);
		await render(hbs` <UiComponents::Pagination
			@pageBasedType           = {{true}}
			@count                   = {{this.count}}
			@perPage                 = {{30}}
			@page                    = {{1}}/>
		`);

		assert
			.dom(PAGINATION_BAR)
			.doesNotExist(
				'Pagination bar is not visible when count (29) < perPage (30)'
			);

		this.set('count', 31);

		assert
			.dom(PAGINATION_BAR)
			.exists(
				{ count: 1 },
				'Pagination bar is visible when count (31) > perPage (30)'
			);
	});

	// 2.
	test('Should render pagination component with 4 link', async function (assert) {
		await render(hbs`<UiComponents::Pagination
			@pageBasedType           = {{true}}
			@count                   = {{100}}
			@perPage                 = {{30}}
			@page                    = {{1}}
			@paginationDetailPreText = {{"fs.common.showing"}}
			@showPaginationDetails   = {{false}}
			@hideMany                = {{true}} />
		`);

		assert.dom('[data-test-id="results-pagination"]').exists({ count: 1 });
		assert.dom('.pagination__page').exists({ count: 4 });
		assert
			.dom('[data-test-id="previous-btn"]')
			.hasClass('pagination__link--disabled');
		assert.dom('[data-test-id="pagination-active"]').hasText('1');
	});

	// 3.
	test('Should render Gap(three dots) when the pagination counts gets too large', async function (assert) {
		await render(hbs`<UiComponents::Pagination
			@pageBasedType           = {{true}}
			@count                   = {{1000}}
			@perPage                 = {{30}}
			@page                    = {{1}}
			@paginationDetailPreText = {{"fs.common.showing"}}
			@showPaginationDetails   = {{false}}
			@hideMany                = {{true}} />
		`);

		assert.dom('[data-test-id="pagination-gap"]').exists({ count: 1 });

		// click link button
		await click(findAll('.pagination__page')[4]);

		// should fix this case
		// assert.dom('[data-test-id="pagination-gap"]').exists({ count: 2 });

		assert.dom(findAll('.pagination__page').pop()).hasText('34');
	});

	// 4.
	test('Should check the actions for next & previous', async function (assert) {
		// simulate update happened in the parent component & rebind page param
		let fake = sinon.fake((page) => this.set('page', page));

		this.set('page', 1); // init page
		this.set('onPageChange', fake);
		await render(hbs`
			<UiComponents::Pagination
			@pageBasedType           = {{true}}
			@count                   = {{1000}}
			@perPage                 = {{10}}
			@page                    = {{this.page}}
			@paginationDetailPreText = {{"fs.common.showing"}}
			@showPaginationDetails   = {{false}}
			@hideMany                = {{true}}
			@onPageChange            = {{this.onPageChange}} />
		`);

		assert.dom('[data-test-id="pagination-active"]').hasText('1');

		// click next button to goto page 2
		await click('[data-test-id="next-btn"]');

		assert.ok(fake.calledWith(2));
		assert.dom('[data-test-id="pagination-active"]').hasText('2');

		// click next button twice
		await click('[data-test-id="next-btn"]');

		assert.ok(fake.calledWith(3));
		assert.dom('[data-test-id="pagination-active"]').hasText('3');

		await click('[data-test-id="next-btn"]');

		assert.ok(fake.calledWith(4));
		assert.dom('[data-test-id="pagination-active"]').hasText('4');

		// click previous button twice
		await click('[data-test-id="previous-btn"]');

		assert.ok(fake.calledWith(3));
		assert.dom('[data-test-id="pagination-active"]').hasText('3');
	});

	// 5.
	test('Should check perPage count dropdown and its update action', async function (assert) {
		const PER_PAGE_DROPDOWN = [10, 20, 30, 40, 50];
		const DROPDOWN_TRIGGER = '.pagination-count .ember-basic-dropdown-trigger';
		const DROPDOWN_LIST_ITEM =
			'.pagination-count .ember-basic-dropdown-content ul li';
		let spy = sinon.spy();

		this.set('onPerPageChange', spy);
		await render(hbs` <UiComponents::Pagination
			@pageBasedType = {{true}}
			@count         = {{50}}
			@perPage       = {{20}}
			@updateCount   = {{true}}
			@onPerPageChange = {{this.onPerPageChange}}
			/>
    `);

		assert
			.dom('[data-test-id="update-per-page"]')
			.hasText(this.intl.t('fs.common.showing_per_page', {"count":20}));

		// Open dropdown
		await click(DROPDOWN_TRIGGER);
		assert
			.dom(`${DROPDOWN_LIST_ITEM} > .basic-dropdown-item`)
			.exists({ count: PER_PAGE_DROPDOWN.length });

		assert
			.dom(`${DROPDOWN_LIST_ITEM} > .basic-dropdown-item`)
			.findElements()
			.forEach((el, i) => {
				const EXPECTED_TEXT = `${this.intl.t('fs.common.count_per_page', {count: PER_PAGE_DROPDOWN[i]})}`;
				assert.equal(
					el.innerText,
					EXPECTED_TEXT,
					`Dropdown content is '${EXPECTED_TEXT}' as expected`
				);
			});

		// Select per_page = 30
		await click(`[data-test-perpage="30"]`);

		assert.ok(
			spy.calledOnceWithExactly(30),
			'Dropdown callback was called with count "30" as expected, when clicked on it'
		);
	});

	// 6.
	test('Should test chevron icons in LTR/RTL mode in full/bottom pagination mode', async function (assert) {
		stubCurrentUser();

		const renderComponent = async () => {
			await render(hbs`<UiComponents::Pagination
			@pageBasedType           = {{this.isPageBasedType}}
			@count                   = {{100}}
			@perPage                 = {{30}}
			@page                    = {{1}}
			@paginationDetailPreText = {{"fs.common.showing"}}
			@showPaginationDetails   = {{false}}
			@hideMany                = {{true}}/>
		`);
		};

		this.set('isPageBasedType', true);
		await renderComponent(); // non RTL

		assert.dom('.pagination__arrow:first-child').hasClass('chevron-left'); // <
		assert.dom('.pagination__arrow:last-child').hasClass('chevron-right'); // >

		stubCurrentUser({isRtl: true}); // RTL
		await renderComponent();

		assert.dom('.pagination__arrow:first-child').hasClass('chevron-left'); // <
		assert.dom('.pagination__arrow:last-child').hasClass('chevron-right'); // >
	});

	// 7.
	test('Should check perPage count from custom per page  dropdown and its update action', async function (assert) {
		const DROPDOWN_TRIGGER = '.pagination-count .ember-basic-dropdown-trigger';
		const DROPDOWN_LIST_ITEM =
			'.pagination-count .ember-basic-dropdown-content ul li';
		let spy = sinon.spy();

		this.set('onPerPageChange', spy);
		this.set('tablePerPageCounts', [30, 50, 80, 100]);
		await render(hbs` <UiComponents::Pagination
			@pageBasedType				= {{true}}
			@count								= {{73}}
			@perPage							= {{50}}
			@updateCount					= {{true}}
			@onPerPageChange			= {{this.onPerPageChange}}
			@customPerPageCounts	= {{this.tablePerPageCounts}}
			/>
		`);

		assert
			.dom('[data-test-id="update-per-page"]')
			.hasText(this.intl.t('fs.common.showing_per_page', {"count":50}));

		// Open dropdown
		await click(DROPDOWN_TRIGGER);
		assert
			.dom(`${DROPDOWN_LIST_ITEM} > .basic-dropdown-item`)
			.exists({ count: this.tablePerPageCounts.length });

		assert
			.dom(`${DROPDOWN_LIST_ITEM} > .basic-dropdown-item`)
			.findElements()
			.forEach((el, i) => {
				const EXPECTED_TEXT = `${this.intl.t('fs.common.count_per_page', {count: this.tablePerPageCounts[i]})}`;
				assert.equal(
					el.innerText,
					EXPECTED_TEXT,
					`Dropdown content is '${EXPECTED_TEXT}' as expected`
				);
			});

		// Select per_page = 80
		await click(`[data-test-perpage="80"]`);

		assert.ok(
			spy.calledOnceWithExactly(80),
			'Dropdown callback was called with count "80" as expected, when clicked on it'
		);
	});
});
