import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import breadCrumb from 'freshservice/tests/pages/components/ui-components/workspace/breadcrumb';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { LATEST_ZOOM_VERSION } from 'freshservice/constants/collaboration';

const ESM_TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

module('Integration | Component | Admin | Collaborate | zoom', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	async function renderComponent(){
		return render(hbs`<Admin::Collaborate::Zoom />`);
	}

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
        this.store.pushPayload(workspaceListData);
        stubCurrentAccount({
            ...ESM_TEST_ACCOUNT,
            currentWorkspaceId: 1,
            hasOrIsOldSandboxAccount: false,
        });
	});

	test('should render breadcrumb properly', async function(assert) {
        await renderComponent();
        assert.dom('.long-breadcrumbs').exists('Breadcrumb rendered properly');
        assert.ok(breadCrumb.globalWorkspace);
        assert.dom('[data-test-id="collaborate-title"]').exists('First level rendered properly');
        assert.dom('[data-test-id="zoom-details-id"]').exists('Second level rendered properly');
    });

	test('should show reauthorize URL when zoom exists but version is outdated', async function(assert) {
        stubCurrentAccount({
            currentWorkspaceId: 1,
			installedApps: {
				zoom: { app_version: '1' }
			}
		});
		await renderComponent();

		const proceedLink = document.querySelector('.config-proceed');
		assert.ok(proceedLink);
		assert.ok(proceedLink.href.includes('reauthorize=true'));
		assert.ok(proceedLink.href.includes(`target_version=${LATEST_ZOOM_VERSION}`));
	});
})