import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import AppInstallPage from 'freshservice/tests/pages/components/ui-components/app-install-page';

const TEST_APP = {
	icon: 'slack',
	title: 'Slack',
	description: 'Slack app description',
	badge: 'Beta',
	badgeClass: "ember-badge-warning",
	overview: "admin/servicebot/msteams/overview",
	howToInstall: "admin/servicebot/msteams/how-to-install",
	screenshots: [{
		url: '/a/assets/images/msteams-screenshots/get-instant-help.svg',
		altText: 'get instant help'
	}]
};
module('Integration | Component | ui-components/app-install-page', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	async function renderComponent(){
		return render(hbs`
				<UiComponents::AppInstallPage
					@app={{this.app}}
					@onInstallHandler={{this.onInstallHandler}}
					@installLabel = {{this.installLabel}}
				/>
			`);
	}

	hooks.beforeEach(function(){
		this.app = {...TEST_APP};
		this.onInstallHandler = ()=>{/*do nothing*/}
		this.installLabel='';
	});

  test('it should render app install page with badge and screenshots', async function(assert) {

		await renderComponent();

    assert.ok(AppInstallPage.isVisible, 'should render app install page');
		assert.ok(AppInstallPage.titleBadge.isVisible, 'should render title badge');
		assert.ok(AppInstallPage.titleBadge.class.includes(this.app.badgeClass), 'should have expected badge class');
		assert.equal(AppInstallPage.titleBadge.text, this.app.badge, 'should render passed badge text');
		assert.ok(AppInstallPage.screenshots.isVisible, 'should render screenshots');
		assert.equal(AppInstallPage.screenshots.children.length, this.app.screenshots.length, 'should render all screenshots');
  });

	test('it should render app install page without badge and screenshots', async function(assert) {
		this.app.screenshots = [];
		this.app.badge = '';

		await renderComponent();

		assert.notOk(AppInstallPage.titleBadge.isVisible, 'should not render title badge');
		assert.notOk(AppInstallPage.screenshots.isVisible, 'should not render screenshots');
  });

	test('it should render expected install button text ', async function(assert) {
		this.installLabel = 'fs.common.enable_link_text'
		await renderComponent();

		assert.equal(AppInstallPage.installButton.text, this.intl.t('fs.common.enable_link_text'), 'should render expected install button text');
  });

	test('it should invoke the onInstallHandler when clicked', async function(assert) {

		const sinon = getSinonContext();
		const onInstallHandlerSpy = sinon.stub(this, 'onInstallHandler');
		await renderComponent();

		await AppInstallPage.installButton.click();
		assert.ok(onInstallHandlerSpy.calledOnce, 'should invoke onInstallHandler when clicked');
  });

	module('App in-progress', function(hooks){
		hooks.beforeEach(function(){
			this.app.isInProgress = true;
		});

		test('it should disable install button show in-progress message when app.isInProgress is true', async function(assert) {
			this.app.inProgressMessage = 'Uninstall in progress';
			await renderComponent();
	
			assert.ok(AppInstallPage.installButton.isDisabled, 'should disable install button');
			assert.equal(AppInstallPage.inProgressMsgText, this.app.inProgressMessage, 'should render expected in-progress message');
		});
	
		test('it should show default in-progress message when app.isInProgressMessage is not passed', async function(assert) {
			await renderComponent();
	
			assert.ok(AppInstallPage.installButton.isDisabled, 'should disable install button');
			assert.equal(AppInstallPage.inProgressMsgText, this.intl.t('fs.app_install.inProgressMsg'), 'should render expected in-progress message');
		});
	})
});
