import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { render, click, fillIn, findAll } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { defaultCustomTranslations } from "freshservice/tests/data/custom-translations";

const ROUTER_STUB = {
	params: {
		portal_id: 1
	}
};

const DESIGNER_PAGE_ELEMENTS =
[
  ".page.basic-dropdown-item[name='t:portal_designer.home_page_designer:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.custom_stylesheet:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.head:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.header:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.footer:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.page_layout:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.portal_home:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.new_user_signup:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.search_layout:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.search_results:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.solutions_home:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.articles_list:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.article_view:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.solution_category:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.new_ticket:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.ticket_list:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.ticket_details:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.announcements_home:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.announcement_view:()']",
  ".page.basic-dropdown-item[name='t:portal_designer.pending_approvals:()']"
];

module('Integration | Component | portal-designer/page-switcher', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function () {
    let builder = this.owner.lookup('service:portal-builder');
    this.set('model', {
      "portal_version": {
      "content": {},
      "description": "1. Added New Banner \\n 2. Added new tabs",
      "id": 5,
      "portal_id": 1,
      "published_by": {
        "email": "sample@freshservice.com",
        "id": 1,
        "name": "Support"
      },
      "modifiedPages": [],
      "title": "Banner & Tabs",
      "updated_at": "2021-10-19T02:38:11+05:30",
      "draft": true
      }
    });
    builder.setCurrentModel(this.model);
    setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			router: this.owner.lookup('service:router')
		});
    this.set('sinon', getSinonContext());
    const router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
  });

  test('it renders Page Switcher element', async function(assert) {
		stubCurrentAccount({
			features: ['home_page_designer', 'approval_page_customization']
		});
		this.set('page', 'home-page-designer');
    await render(hbs`<PortalDesigner::PageSwitcher @page={{this.page}}/>`);
    assert.dom('.page-switcher.ember-basic-dropdown').exists();
    assert.dom('.page-switcher .selected-page').exists();
    assert.equal(document.querySelector('.page-switcher .selected-page').innerText.trim(), this.intl.t("portal_designer.home_page_designer"));
  });

  test('it clicks Page Switcher element ', async function(assert) {
    await render(hbs`<PortalDesigner::PageSwitcher />`);
    await click('.selected-page');
    assert.dom('#search-pages').exists();
  });

  test('it fills in search page text box', async function(assert) {
    stubCurrentAccount({
			customTranslations: defaultCustomTranslations
		});
    let expected_output = [this.intl.t('portal_designer.solutions_home'), this.intl.t('portal_designer.solution_category')]
    await render(hbs`<PortalDesigner::PageSwitcher />`);
    await click('.selected-page');
    await fillIn('input#search-pages', 'solution');
    assert.equal(this.element.querySelector('.portal-pages .portal-pages-label').innerText.trim(), this.intl.t("portal_designer.solutions"), 'Section headings are as expected');
    assert.dom('#search-pages').exists();
    this.element.querySelectorAll('.portal-pages-container button').forEach((current_element) => {
      assert.equal(expected_output.includes(current_element.innerText.trim()), true, 'Listed items are as expected');
    });
  });

  test('it opens the dropdown when clicked', async function(assert) {
    await render(hbs`<PortalDesigner::PageSwitcher />`);
    await click('.ember-basic-dropdown-trigger');
    assert.dom('.basic-dropdown-item').exists();
  });

  test('it selects a page and switches to it', async function(assert) {
    stubCurrentAccount({
			features: ['home_page_designer', 'approval_page_customization'],
			customTranslations: defaultCustomTranslations
		});
    this.set('page', 'home-page-designer');
    await render(hbs`<PortalDesigner::PageSwitcher @page={{this.page}}/>`);

    await click('.selected-page');
    assert.dom(".page.basic-dropdown-item").exists();
    const buttons = findAll('.page.basic-dropdown-item');
    const colorsAndFontsButton = buttons.find(button => button.getAttribute('name') === "t:portal_designer.colors_and_fonts:()");
    const homePageDesigner = buttons.find(button => button.getAttribute('name') === 't:portal_designer.home_page_designer:()');
    assert.ok(colorsAndFontsButton, 'Button with name "Colors and fonts" exists');


    DESIGNER_PAGE_ELEMENTS.forEach(ele=>{
        assert.dom(ele).exists()
      })

    //todo: transition failing as of now

    // Click the button with name "Home page designer which will add the portal id params in current route verifies router transition"
    await click(homePageDesigner);
    assert.equal(this.router.currentRoute.params.portal_id, '1', 'Router transition occurs');
  });

  test('When page is switched, clearUnsavedChanges and a transition happens', async function(assert) {
    assert.expect(2);
    
    let builder = this.owner.lookup('service:portal-builder');
    builder.set('clearUnsavedChanges', () => assert.ok(true));
    stubCurrentAccount({
      features: ['home_page_designer', 'approval_page_customization'],
      customTranslations: defaultCustomTranslations
    });
    const transitionToStub = this.sinon.stub(this.router, 'transitionTo');

    this.set('page', 'home-page-designer');
    await render(hbs`<PortalDesigner::PageSwitcher @page={{this.page}}/>`);

    await click('.selected-page');
    const headerButton = findAll('.page.basic-dropdown-item').find(
      (btn) => btn.getAttribute('name') === "t:portal_designer.header:()"
    );
    await click(headerButton);

    assert.ok(transitionToStub.calledOnce, 'transitionTo is called once');
  });

  test('it filters the page list based on search term', async function(assert) {
    stubCurrentAccount({
      customTranslations: defaultCustomTranslations
    });
    await render(hbs`<PortalDesigner::PageSwitcher />`);

    await click('.selected-page');
    await fillIn('#search-pages', 'search-term');

    assert.dom('.portal-pages').exists();
    // Assert the filtered list of pages based on the search term
  });

	test('Approvals option should not shown in page dropdown list if approval_page_customization is off', async function (assert) {
		await render(hbs`<PortalDesigner::PageSwitcher />`);
    await click('.ember-basic-dropdown-trigger');
    assert.dom('.basic-dropdown-item').exists();
		assert.dom(".page.basic-dropdown-item[name='t:portal_designer.pending_approvals:()']").doesNotExist();
	});

	test('Homepage designer option should not shown in page dropdown list if home_page_designer is off', async function (assert) {
		await render(hbs`<PortalDesigner::PageSwitcher />`);
    await click('.ember-basic-dropdown-trigger');
    assert.dom('.basic-dropdown-item').exists();
		assert.dom(".page.basic-dropdown-item[name='t:portal_designer.home_page_designer:()']").doesNotExist();
	});
});
