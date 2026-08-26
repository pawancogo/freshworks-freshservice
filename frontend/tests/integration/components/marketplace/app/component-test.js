import { module, test, assert } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { click, render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import Service from '@ember/service';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

// eslint-disable-next-line ember/no-classic-classes
const widgetsSidebar = Service.extend({
  addtoWidgets(app, bool) {
    assert.true(bool);
    assert.false(app.activated);
  }
});

const app = {
  trigger:(args)=>{
    if(args.type=='app.deactivated')return 'deactivated';
  },
  element: {
    addEventListener: (event, listner)=>{// eslint-disable-line
    },
    removeEventListener: (event, listner) =>{// eslint-disable-line

    }
  },
  displayName: 'name',
  activated: false,
  parentWidgetId:{},
};

module('Integration | Component | marketplace-app', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

  hooks.beforeEach(function(){
    app.activated=false;
    this.set('app', app);
		this.sinon = getSinonContext();
  });

  test('background app load test', async function(assert){
    await render(hbs`<Marketplace::App @placeholder = 'ticket_background' @app = {{this.app}} @page = 'ticket'/>`);
    assert.true(app.activated);
  });

  test('sidebar app load test', async function(assert){
    assert.expect(2);
    this.owner.register('service:widgets-sidebar', widgetsSidebar);
    await render(hbs`<Marketplace::App @placeholder = 'ticket_sidebar' @app = {{this.app}} @page = 'ticket'/>`);
  });

  test('ticket_requester_info app load test', async function(assert){
    assert.expect(2);
    this.owner.register('service:widgets-sidebar', widgetsSidebar);
    await render(hbs`<Marketplace::App @placeholder = 'ticket_requester_info' @app = {{this.app}} @page = 'ticket'/>`);

  });

  test('ticket_top_navigation app load test', async function(assert){
    await render(hbs`<Marketplace::App @placeholder = 'ticket_top_navigation' @app = {{this.app}} @page = 'ticket'/>`);
    await click('[data-test-id="icon-app-button"]');
    assert.true(app.activated);
  });

	test('skipSidebarSetup does not call widgets-sidebar addtoWidgets', async function (assert) {
		// The mock registered in other tests asserts when addtoWidgets runs; to assert it never runs, spy the real service.
		const widgetsSidebarService = this.owner.lookup('service:widgets-sidebar');
		const addToWidgetsSpy = this.sinon.spy(widgetsSidebarService, 'addtoWidgets');

		await render(hbs`<Marketplace::App
			@placeholder="ticket_sidebar"
			@app={{this.app}}
			@page="ticket"
			@skipSidebarSetup={{true}}
		/>`);

		assert.notOk(addToWidgetsSpy.called);
	});

	test('openByDefault activates the app and expands the accordion', async function (assert) {
		await render(hbs`<Marketplace::App
			@placeholder="ticket_sidebar"
			@app={{this.app}}
			@page="ticket"
			@openByDefault={{true}}
		/>`);

		assert.true(app.activated);
		assert.dom('[data-test-id="ui-accordion-trigger"]').hasAttribute('aria-expanded', 'true');
		assert.dom('.expandable-app .ember-svg.invert-x').exists();
	});

});
