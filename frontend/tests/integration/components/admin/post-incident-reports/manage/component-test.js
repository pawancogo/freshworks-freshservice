import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { t } from 'ember-intl/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import manage from 'freshservice/tests/pages/components/admin/post-incident-reports/manage/manage';
import Service from '@ember/service';
import { TAB_SETTINGS } from 'freshservice/constants/admin/post-incident-reports/manage';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

module(
	'Integration | Component | Admin | post-incident-reports/manage',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		async function renderComponent() {
			return render(hbs`<Admin::PostIncidentReports::Manage />`);
		}

		hooks.beforeEach(async function () {
			stubCurrentAccount(STUB_ACCOUNT);
		});

		test('it renders', async function (assert) {
			class RouterStub extends Service {
				currentRoute = {
					name: 'admin.post-incident-reports.manage.templates',
				};
			}
			this.owner.register('router:main', RouterStub);
			await renderComponent();
			const tabs = manage.postIncidentReports.tabs.tabsList;
			assert.expect(3 + 2 * tabs.length);
			assert.ok(manage.postIncidentReports.isVisible, 'Component is visible');
			assert.equal(
				manage.postIncidentReports.postIncidentReportsTitle.text,
				t('fs.post_incident_report.manage.title'),
				'PIR title is rendered'
			);
			assert.equal(
				tabs.length,
				TAB_SETTINGS.length,
				`${TAB_SETTINGS.length} tabs are rendered`
			);
			tabs.forEach((tab, index) => {
				assert.equal(
					tab.title.text,
					t(TAB_SETTINGS[index].title),
					'tab title is rendered'
				);
				assert.equal(
					tab.routeName,
					`#${TAB_SETTINGS[index].name}`,
					'route name is added'
				);
			});
		});

		test('should be able to switch routes', async function (assert) {
			const router = this.owner.lookup('service:router');
			this.sinon = getSinonContext();
			this.sinon.stub(router, 'transitionTo');
			await renderComponent();
			const tabs = manage.postIncidentReports.tabs.tabsList;
			await tabs[1].click();
			assert.ok(
				router.transitionTo.calledWithExactly(TAB_SETTINGS[1].route),
				'tab route is working correctly'
			);
		});
	}
);
