import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from "ember-cli-htmlbars";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import breadCrumb from 'freshservice/tests/pages/components/ui-components/workspace/breadcrumb';

module('Integration | Component | admin/connector-apps/not-found', function(hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupMirage(hooks);

    hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
	});

    test('it renders breadcrumbs correctly', async function(assert) {
        stubCurrentAccount({ currentWorkspaceId: 1, isSingleWsMode: false });
        await render(hbs`<Admin::ConnectorApps::NotFound />`);

        assert.ok(breadCrumb.globalWorkspace);
        assert.dom('.breadcrumb-item').hasText(this.intl.t("fs.connector_apps.title"), 'Breadcrumb text is rendered correctly');
    });
});
