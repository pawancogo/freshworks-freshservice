import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { set } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import sinon from 'sinon';
import { selectChoose } from 'ember-power-select/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import { STATUS_OPTIONS } from 'freshservice/constants/solutions/article';
import Solutions from 'freshservice/tests/pages/components/module-solutions/common';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution']
};

const ArticleStatusFilterPage = Solutions.table.articleStatusFilter;
const ModalPage = Solutions.table.articleStatusFilterModal;
const ALL_LIFECYCLE_STATUSES_QUERY_PARAM = STATUS_OPTIONS.map(({ value }) => String(value)).join(',');

async function renderArticleStatusFilter() {
	await render(hbs`
		<ModuleSolutions::ArticleTable::TableHeader::ArticleStatusFilter />
	`);
}

/** Updates the stubbed `currentRoute` getter to return the given queryParams. */
function givenRoute(currentRouteStub, queryParams) {
	currentRouteStub.get(() => ({ queryParams }));
}

async function openArticleStatusFilterModalFromButton() {
	await ArticleStatusFilterPage.clickFilterButton();
	await settled();
}

async function renderAndOpenModal() {
	await renderArticleStatusFilter();
	await openArticleStatusFilterModalFromButton();
}

function firstTransitionQueryParams(router) {
	return router.transitionTo.firstCall.args[1].queryParams;
}

module('Integration | Component | module-solutions/article-table/table-header/article-status-filter', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({ temp_features: ['mee_article_lifecycle'] });

		this.sinon = getSinonContext();
		this.router = this.owner.lookup('service:router');
		this.currentRouteStub = this.sinon.stub(this.router, 'currentRoute').get(() => ({
			queryParams: {},
			params: { filter_type: 'all_articles' }
		}));
		this.sinon.stub(this.router, 'transitionTo');

		this.intl = this.owner.lookup('service:intl');
		set(this, 'toggleModal', true);
		set(this, 'onClose', sinon.stub());
	});

	test('Should display the filter button without count badge when no filters are active | TC-61823935 | TC-61823950', async function (assert) {
		await renderArticleStatusFilter();

		assert.ok(ArticleStatusFilterPage.filterButtonVisible);
		assert.notOk(ArticleStatusFilterPage.countBadgeExists);
	});

	test('Should render the applied badge from status and review_status query params | TC-61823951 | TC-61823952 | TC-61823953', async function (assert) {
		givenRoute(this.currentRouteStub, { status: '1,2' });
		await renderArticleStatusFilter();
		assert.equal(ArticleStatusFilterPage.countBadgeText, '1', 'should show the 1 badge when status applied');

		givenRoute(this.currentRouteStub, { review_status: 'within' });
		await renderArticleStatusFilter();
		assert.equal(ArticleStatusFilterPage.countBadgeText, '1', 'should show the 1 badge when review_status applied');

		givenRoute(this.currentRouteStub, { status: '3', review_status: 'past' });
		await renderArticleStatusFilter();
		assert.equal(ArticleStatusFilterPage.countBadgeText, '2', 'should show the 2 badge when status and review_status applied');
	});

	test('Should not display an applied filter count badge when review_status is all articles as default value', async function (assert) {
		givenRoute(this.currentRouteStub, { review_status: null });

		await renderArticleStatusFilter();

		assert.notOk(ArticleStatusFilterPage.countBadgeExists);
	});

	test('Should close the modal without transitioning when cancel is clicked, including after unsaved edits', async function (assert) {
		await renderAndOpenModal();
		assert.ok(ModalPage.exists, 'modal should be opened');

		await ModalPage.clickModalCancel();
		await settled();
		assert.notOk(this.router.transitionTo.called, 'should not transition when cancel is clicked');
		assert.notOk(ModalPage.exists, 'modal should be closed');

		await openArticleStatusFilterModalFromButton();
		await FormFields.autocompleteSelectMultipleWithoutSearch('status', '1'); // 1 is in review
		await ModalPage.clickModalCancel();
		await settled();

		assert.notOk(this.router.transitionTo.called, 'should not transition when cancel is clicked');
		assert.notOk(ModalPage.exists);
	});

	test('Should keep the applied filter badge after closing the modal with cancel when route query params still hold filters', async function (assert) {
		givenRoute(this.currentRouteStub, { status: '1', review_status: 'within' });

		await renderArticleStatusFilter();

		assert.equal(ArticleStatusFilterPage.countBadgeText, '2', 'should show the 2 badge when status and review_status applied');

		await openArticleStatusFilterModalFromButton();
		assert.ok(ModalPage.exists, 'modal should be open');

		await ModalPage.clickModalCancel();
		await settled();

		assert.notOk(ModalPage.exists);
		assert.equal(ArticleStatusFilterPage.countBadgeText, '2', 'should show the 2 badge when status and review_status applied');
	});

	test('Should reopen the filter modal with fields reflecting route query params when reset is clicked', async function (assert) {
		givenRoute(this.currentRouteStub, { status: '3', review_status: 'past' });

		await renderArticleStatusFilter();

		await openArticleStatusFilterModalFromButton();
		assert.ok(ModalPage.resetButtonExists, 'reset button should be visible when URL carries filters');

		await ModalPage.clickModalCancel();
		await settled();

		await openArticleStatusFilterModalFromButton();

		assert.ok(ModalPage.resetButtonExists, 'reset button should be visible when URL carries filters');
	});

	test('Should render all options in expected order for article status and review date filters | TC-61823936 | TC-61823937 | TC-61823946', async function (assert) {
		await renderAndOpenModal();

		await ModalPage.openArticleStatusDropdown();
		await settled();
		assert.equal(ModalPage.dropdownOptions.length, 5, 'should render 5 lifecycle status options');
		assert.ok(ModalPage.dropdownOptions[0].text.includes(this.intl.t('fs.common.draft')));
		assert.ok(ModalPage.dropdownOptions[1].text.includes(this.intl.t('fs.common.in_review')));
		assert.ok(ModalPage.dropdownOptions[2].text.includes(this.intl.t('fs.common.edits_suggested')));
		assert.ok(ModalPage.dropdownOptions[3].text.includes(this.intl.t('fs.common.approved')));
		assert.ok(ModalPage.dropdownOptions[4].text.includes(this.intl.t('fs.common.published')));
		await ModalPage.openArticleStatusDropdown();
		await settled();

		await ModalPage.openReviewDateDropdown();
		await settled();
		assert.equal(ModalPage.dropdownOptions.length, 3);
		assert.ok(ModalPage.dropdownOptions[0].text.includes(this.intl.t('fs.solutions.article.filters.all_articles_review')));
		assert.ok(ModalPage.dropdownOptions[1].text.includes(this.intl.t('fs.solutions.article.filters.within_review_date')));
		assert.ok(ModalPage.dropdownOptions[2].text.includes(this.intl.t('fs.solutions.article.filters.past_review_date')));
	});

	test('Should transition with status query param when any status option is selected | TC-61823938', async function (assert) {
		await renderAndOpenModal();

		await FormFields.autocompleteSelectMultipleWithoutSearch('status', '0'); // draft
		await ModalPage.clickApply();

		assert.ok(this.router.transitionTo.calledOnce);
		assert.equal(firstTransitionQueryParams(this.router).status, '1');
	});

	test('Should transition with all five status ids when every lifecycle option is selected', async function (assert) {
		await renderAndOpenModal();

		for (const row of STATUS_OPTIONS) {
			await selectChoose(ModalPage.statusFieldScope, this.intl.t(row.labelKey));
			await settled();
		}
		await ModalPage.clickApply();

		assert.equal(firstTransitionQueryParams(this.router).status, ALL_LIFECYCLE_STATUSES_QUERY_PARAM);
	});

	test('Should transition with review_status when only a review date filter is selected', async function (assert) {
		await renderAndOpenModal();

		await FormFields.selectSingleByText('reviewDate', this.intl.t('fs.solutions.article.filters.past_review_date'));
		await ModalPage.clickApply();

		assert.equal(firstTransitionQueryParams(this.router).review_status, 'past');
	});

	test('Should transition with combined status and review_status when both filters are set | TC-61823949', async function (assert) {
		await renderAndOpenModal();

		await FormFields.autocompleteSelectMultipleWithoutSearch('status', '0');
		await FormFields.selectSingleByText('reviewDate', this.intl.t('fs.solutions.article.filters.past_review_date'));
		await ModalPage.clickApply();

		const queryParams = firstTransitionQueryParams(this.router);
		assert.equal(queryParams.status, '1', 'should transition with status query param when any status option is selected');
		assert.equal(queryParams.review_status, 'past', 'should transition with review_status when only a review date filter is selected');
	});

	test('Should transition with one status when removed one status after selected two status | TC-61823965', async function (assert) {
		await renderAndOpenModal();

		await selectChoose(ModalPage.statusFieldScope, this.intl.t('fs.common.draft'));
		await settled();
		await selectChoose(ModalPage.statusFieldScope, this.intl.t('fs.common.in_review'));
		await settled();
		assert.equal(ModalPage.statusChipRemoveCount, 2, 'two lifecycle chips (draft + in review)');
		await ModalPage.clickFirstStatusSelectionRemove();
		await settled();
		await ModalPage.clickApply();

		assert.equal(firstTransitionQueryParams(this.router).status, '3', 'removing first chip (draft) leaves in review');
	});

	test('Should honor route status when route review_status is null', async function (assert) {
		givenRoute(this.currentRouteStub, { status: '1', review_status: null });

		await renderAndOpenModal();

		assert.equal(ModalPage.statusChipRemoveCount, 1, 'should show draft status option when status 1 is selected');
		assert.ok(
			ModalPage.reviewDateTriggerText.includes(this.intl.t('fs.solutions.article.filters.all_articles_review')),
			'should show all articles review option when review_status is null'
		);
	});

	test('Should render review date from urlReviewDateStatusParam in standalone modal', async function (assert) {
		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader::ArticleStatusFilter::ArticleStatusFilterModal
				@toggleModal={{this.toggleModal}}
				@onClose={{this.onClose}}
				@urlReviewDateStatusParam="within"
			/>
		`);

		assert.ok(
			ModalPage.reviewDateTriggerText.includes(this.intl.t('fs.solutions.article.filters.within_review_date')),
			'should show review date field shows urlReviewDateStatusParam (within)'
		);
	});

	test('Should clear active filters when reset is clicked | TC-61823954', async function (assert) {
		givenRoute(this.currentRouteStub, { status: '1' , review_status: 'past' });
		await renderAndOpenModal();

		await ModalPage.clickReset();
		await settled();

		assert.equal(ModalPage.statusChipRemoveCount, 0, 'should clear status selection when reset is clicked');
		assert.ok(
			ModalPage.reviewDateTriggerText.includes(this.intl.t('fs.solutions.article.filters.all_articles_review')),
			'should reset review date to all articles review option'
		);
		assert.notOk(ModalPage.resetButtonExists, 'should not show reset button when no filters are active');
	});

	test('Should transition with cleared filters and page 1 when apply is clicked | TC-61823969', async function (assert) {
		await renderAndOpenModal();

		await ModalPage.clickApply();

		assert.ok(this.router.transitionTo.calledOnce, 'should transition to solutions.index.all_articles');
		await settled();
		assert.notOk(ModalPage.exists, 'should close modal after apply is clicked');
		const queryParams = firstTransitionQueryParams(this.router);
		assert.equal(queryParams.page, 1, 'should set page to 1');
		assert.equal(queryParams.status, null, 'should clear status');
		assert.equal(queryParams.review_status, null, 'should clear review_status');
	});

	test('Should carry existing query params forward (including empty strings), reset page, and clear status or review when applying defaults', async function (assert) {
		givenRoute(
			this.currentRouteStub,
			{
				included_workspaces: '1,2',
				excluded_workspaces: '',
				language: 'es',
				sort_by: 'updated_at',
				dir: 'desc'
			}
		);

		await renderAndOpenModal();
		await ModalPage.clickApply();

		const queryParams = firstTransitionQueryParams(this.router);
		assert.equal(queryParams.included_workspaces, '1,2');
		assert.equal(queryParams.excluded_workspaces, '');
		assert.equal(queryParams.language, 'es');
		assert.equal(queryParams.sort_by, 'updated_at');
		assert.equal(queryParams.dir, 'desc');
		assert.equal(queryParams.page, 1);
	});

	test('Should preserve status id order from the route when applying', async function (assert) {
		givenRoute(this.currentRouteStub, { status: '3,1' });

		await renderAndOpenModal();
		await ModalPage.clickApply();

		assert.equal(firstTransitionQueryParams(this.router).status, '3,1');
	});

	test('Should transition with review_status when only the review filter is active on the route | TC-61823948', async function (assert) {
		givenRoute(this.currentRouteStub, { review_status: 'within' });

		await renderAndOpenModal();
		assert.ok(ModalPage.resetButtonExists, 'should show reset button when review_status is selected');

		await ModalPage.clickApply();

		const queryParams = firstTransitionQueryParams(this.router);
		assert.equal(queryParams.status, null);
		assert.equal(queryParams.review_status, 'within');
	});

	test('Should transition using currentRouteName when filter_type is missing on the route', async function (assert) {
		givenRoute(this.currentRouteStub, {});

		await renderAndOpenModal();
		await ModalPage.clickApply();

		assert.ok(this.router.transitionTo.calledOnce, 'should transition when apply is clicked');
		assert.equal(this.router.transitionTo.firstCall.args[0], this.router.currentRouteName, 'should transition to the current route name');
	});
});
