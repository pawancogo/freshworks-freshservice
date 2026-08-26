import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';

import { setupRenderingTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import devopsTools from 'freshservice/tests/pages/components/admin/devops-tools';
import errorResponses from 'freshservice/tests/lib/error-responses';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

// Render helper function
async function renderComponent() {
    await render(hbs`<Admin::DevopsTools::Detail::Recipe />`);
}

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	temp_features: ['devops_platform'],
	features: ['devops_platform']
};

module('Integration | Component | Admin | DevopsTools | Detail | Recipe', function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        stubCurrentAccount(STUB_ACCOUNT);
        //eslint-disable-next-line
        let router = this.owner.lookup('router:main');
		router.currentRoute = {
			attributes: {
				recipe_id: '1'
			},
            parent: {
                params:  {
                    id: '1'
                }
            }
		};
		router.setupRouter();
	});

    test('should render all the info in devops detail page when no connections and no recipes and close action', async function (assert) {
        await renderComponent();

        assert.notOk(devopsTools.connectionModal, 'add connection modal should not be shown when modal close action is performed');
    })

    test('handle fetch installed applications in error state', async function (assert) {
        let failureToastrSpy = spyFlashMessage('danger');
        let EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.get('/api/_/devops-platform/applications/installed', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        await renderComponent();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
            'Expected failure toastr is shown'
        );
    })

    test('handle fetch recipes edit in error state', async function (assert) {
        let failureToastrSpy = spyFlashMessage('danger');
        let EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.get('/api/_/devops-platform/recipes/:id/edit', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        await renderComponent();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
            'Expected failure toastr is shown'
        );
    })

    test('should go back to recipe list when you click back button', async function(assert) {
        this.router= this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
        await renderComponent();
        await devopsTools.backToRecipe();
        assert.ok(this.router.transitionTo.calledOnce);
    })
});
