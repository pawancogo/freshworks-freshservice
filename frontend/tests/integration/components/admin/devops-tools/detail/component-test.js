import { module, test } from 'qunit';
import { render, waitFor, click } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';

import { setupRenderingTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import sinon from "sinon";
import Service from '@ember/service';
import devopsTools from 'freshservice/tests/pages/components/admin/devops-tools';
import errorResponses from 'freshservice/tests/lib/error-responses';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

// Render helper function
async function renderComponent() {
    await render(hbs`<Admin::DevopsTools::Detail />`);
}
class MockDevpsService extends Service {
    static self;
    constructor() {
        super(...arguments);
        this.devopsApps = self.server.db.marketplaceApps;
        this.selectedDevopsApp = this.devopsApps[0];
    }
}

class MockMarketplaceAdapterService extends Service {
    marketplaceManager;
    static self;

    constructor() {
        super(...arguments);
        this.marketplaceManager = {
            getCollections: this.getCollections
        }
    }

    initializeMarketplaceManager() {
        return {
            getApps: () => {}
        };
    }

    getCollections() {
        return {
            apps: self.server.db.marketplaceApps
        }
    }
  }

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	temp_features: ['devops_platform'],
	features: ['devops_platform']
};

const ZIP_ATTACHMENT = {
	attachment_url: '',
	canonical_url: '',
	content_type: 'application/zip',
	created_at: new Date(),
	id: 2,
	name: 'test.zip',
	size: 56034,
	updated_at: new Date()
}

module('Integration | Component | Admin | DevopsTools | Detail', function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        stubCurrentAccount(STUB_ACCOUNT);
        this.server.createList('marketplace-app', 1, {name: 'github_connector'});
        this.owner.unregister('service:marketplaceAdapter');
        MockMarketplaceAdapterService.self = this;
        MockDevpsService.self = this;
        this.owner.register('service:devops', MockDevpsService);
        //eslint-disable-next-line
        let router = this.owner.lookup('router:main');
		router.currentRoute = {
			attributes: {
				id: '1'
			},
            queryParams: {
                name: 'azure_devops_connector'
            }
		};
		router.setupRouter();
        this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
	});

    test('should render all the info in devops detail page when no connections and no recipes and close action', async function (assert) {
        this.server.get('/api/_/devops-platform/applications/installed', () => {
            return [
                {
                    id: 1,
                    application_id: 1,
                    name: 'github_connector',
                    label: 'Github',
                    dashboard_url: null
                }
            ];
        });
        await renderComponent();
        await devopsTools.overviewTab();
        assert.ok(devopsTools.overviewTabEmptyState, 'Overview Tab Empty state is visible');
        await devopsTools.connectionTab();
        assert.ok(devopsTools.recipeTabDisabled, 'Recipe tab disabled when there is no connections');
        assert.ok(devopsTools.isEmptyStateConnectionVisible, 'when no connection is there, empty state img should render');

        await devopsTools.createEntityBtn();
        await waitFor('.connection-recipe-modal');
        assert.ok(devopsTools.connectionModal, 'add connection modal should be shown');
        await devopsTools.closeEntityAction();
        assert.notOk(devopsTools.connectionModal, 'add connection modal should not be shown when modal close action is performed');
    })


    test('handle entity edit record', async function(assert) {
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.tripleDotBtn();
        await devopsTools.editEntity();
        await waitFor('.connection-recipe-modal');
        assert.ok(devopsTools.connectionModal, 'Edit connection modal should be shown');
    })

    test('should render all the info in devops detail page when a connections and close action', async function (assert) {
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.overviewTab();
        assert.ok(devopsTools.overviewTabIframe, 'Overview Tab iframe is visible');
        await devopsTools.connectionTab();
        await devopsTools.connectionEntityRowClick();
        await waitFor('.connection-recipe-modal');
        assert.ok(devopsTools.connectionModal, 'add connection modal should be shown');
        await devopsTools.closeEntityAction();
        assert.notOk(devopsTools.connectionModal, 'add connection modal should not be shown when modal close action is performed');
    })

    test('should render all the info in devops detail page when there is a connections and no recipes', async function (assert) {
        this.server.createList('connection', 1)
        await renderComponent();
        await devopsTools.connectionTab();
        assert.notOk(devopsTools.recipeTabDisabled, 'Recipe tab should not disable when there is a connection');
        assert.notOk(devopsTools.isEmptyStateConnectionVisible, 'when there is a connection, empty state img should not render');
        assert.ok(devopsTools.createNewEntityBtnVisible, 'when there is connections, add button should be visible');
        assert.notOk(devopsTools.newConnectionDisabled, 'when there is connections less than 10, it shouldn\'t disable the add button');
        assert.notOk(devopsTools.deleteEntityVisible);
    })

    test('handle the edit connection form submit in success state', async function (assert) {
        const successFlash = spyFlashMessage('success');
        this.server.createList('connection', 1);
        this.server.createList('credential', 1);
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.connectionEntityRowClick();
        await devopsTools.showCreateConnectionStep();
        await devopsTools.fillConnectionName('testing New name')
        await devopsTools.entityFormSubmit();
        assert.equal(devopsTools.connectionEntityRowText, 'testing New name','when the recipes reached 20, should disable the add button');
        assert.ok(successFlash.calledOnce);
    })

    test('handle the edit connection form submit in error state', async function (assert) {
        this.server.createList('connection', 1);
        this.server.createList('credential', 1);
        let failureToastrSpy = spyFlashMessage('danger');
        let EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.put('/api/_/devops-platform/connections/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.connectionEntityRowClick();
        await devopsTools.showCreateConnectionStep();
        await devopsTools.fillConnectionName('testing New name')
        await devopsTools.entityFormSubmit();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
            'Expected failure toastr is shown'
        );
    })

    test('handle the new connection form submit in success state', async function (assert) {
        const successFlash = spyFlashMessage('success');
        this.router= this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
        this.server.createList('credential', 1, {name: 'test'});
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.createEntityBtn();
        await devopsTools.selectCredentialRadioBtn.objectAt(1).click();
        await FormFields.autocompleteSelectMultiple('credentialsStoreId','test', 0);
        await devopsTools.showCreateConnectionStep();
        await devopsTools.fillConnectionName('testing New name');
        await devopsTools.entityFormSubmit();
        assert.equal(devopsTools.connectionEntityRowText, 'testing New name','when the recipes reached 20, should disable the add button');
        assert.ok(successFlash.calledOnce);
    })

    test('should disable new button when the connection reached maximum limit 10', async function (assert) {
        this.server.createList('connection', 10)
        await renderComponent();
        await devopsTools.connectionTab();
        assert.ok(devopsTools.newConnectionDisabled, 'when the connections reached 10, should disable the add button');
    })

    test('handle entity delete record with error state', async function(assert) {
        const failureToastrSpy = spyFlashMessage('danger');
        const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.delete('/api/_/devops-platform/connections/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        this.server.createList('connection', 2);
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.tripleDotBtn();
        await devopsTools.deleteEntity();
        await devopsTools.entityDeleteModal();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
            'Expected failure toastr is shown'
        );
    })

    test('handle entity delete record with success state', async function(assert) {
        const successFlash = spyFlashMessage('success');
        this.server.createList('connection', 2);
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.tripleDotBtn();
        await devopsTools.deleteEntity();
        await devopsTools.entityDeleteModal();
        assert.ok(successFlash.calledOnce);
    })

    test('should render add credentials form submit and close action', async function (assert) {
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.createEntityBtn();
        assert.ok(devopsTools.newCredentialForm, 'Add credential form is visible')
        await devopsTools.selectCredentialRadioBtn.objectAt(1).click();
        assert.notOk(devopsTools.newCredentialForm, 'Add credential form is not visible')
        const handler = sinon.stub().returns({
            credential: {
                name: 'new credential',
                credential_type: 5,
                credential_data : {
                    app_name: 'github_connector', 
                    personal_access_token: 'test1234',
                    grant_type: 5,
                    req_type: 5
                }
            }
        });
        this.server.post('api/_/credentials', handler)
        await devopsTools.selectCredentialRadioBtn.objectAt(0).click();
        await devopsTools.fillCredentialName('new credential');
        await devopsTools.fillPersonalToken('test1234');
        await devopsTools.entityFormSubmit();
        assert.ok(handler.calledOnce);
    })

    test('should handle add credentials form submit error case', async function (assert) {
        const failureToastrSpy = spyFlashMessage('danger');
        const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.createEntityBtn();
        this.server.post('api/_/credentials', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        await devopsTools.fillCredentialName('new credential');
        await devopsTools.fillPersonalToken('test1234');
        await devopsTools.entityFormSubmit();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
            'Expected failure toastr is shown'
        );
    })
    test('should handle add credentials form submit error case in invalid value', async function (assert) {
        const failureToastrSpy = spyFlashMessage('danger');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.createEntityBtn();
        this.server.post('api/_/credentials', {
            errors:[{
                detail : {
                    code: 'invalid_value'
                },
                field: 'test'
            }]
        }, +ERROR_TYPE);
        await devopsTools.fillCredentialName('new credential');
        await devopsTools.fillPersonalToken('test1234');
        await devopsTools.entityFormSubmit();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(this.intl.t('fs.validation.invalid_value', {property: 'test'})),
            'Expected failure toastr is shown'
        );
    })
    test('should handle add credentials form submit error case in duplicate value', async function (assert) {
        const failureToastrSpy = spyFlashMessage('danger');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        await renderComponent();
        await devopsTools.connectionTab();
        await devopsTools.createEntityBtn();
        this.server.post('api/_/credentials', {
            errors:[{
                detail : {
                    code: 'duplicate_value'
                },
                field: 'test'
            }]
        }, +ERROR_TYPE);
        await devopsTools.fillCredentialName('new credential');
        await devopsTools.fillPersonalToken('test1234');
        await devopsTools.entityFormSubmit();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(this.intl.t('fs.devops.credentials.duplicate_value')),
            'Expected failure toastr is shown'
        );
    })

    test('should render all the info in devops detail page along with button cards when recipes tab is selected and no recipes found', async function (assert) {
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.recipeTab();
        assert.ok(devopsTools.isEmptyStateRecipeVisible, 'when no recipes is there, empty state img should render');

        // Verify the 'Create Recipe' modal when the 'Create Recipe Manually' card is clicked
        await devopsTools.clickCreateRecipeManualCard();
        await waitFor('.connection-recipe-modal');
        assert.ok(devopsTools.connectionModal, 'create recipe modal should be shown');
        await devopsTools.closeEntityAction();

        // Verify the 'Import Recipe' modal when the 'Import Recipe' card is clicked
        await devopsTools.clickImportRecipeCard();
        assert.ok(devopsTools.isImportRecipeModalOpen, 'Import recipe modal should be shown');
        await devopsTools.importRecipeCancel();
    })

    test('handle entity toggle with success state', async function(assert) {
        const successFlash = spyFlashMessage('success');
        this.server.createList('connection', 1);
        this.server.createList('recipe', 1);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.toggleSwitchBtn();
        assert.ok(successFlash.calledOnce);
    });

    test('handle entity toggle with error state', async function(assert) {
        const failureToastrSpy = spyFlashMessage('danger');
        const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.createList('connection', 1);
        this.server.createList('recipe', 1);
        this.server.put('/api/_/devops-platform/recipes/:id/start', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.toggleSwitchBtn();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
            'Expected failure toastr is shown'
        );
    });

    test('should render all the info in devops detail page when there is a connections and recipes', async function (assert) {
        this.server.createList('connection', 1)
        this.server.createList('recipe', 1)
        await renderComponent();
        await devopsTools.recipeTab();
        assert.notOk(devopsTools.recipeTabDisabled, 'Recipe tab should not disable when there is a connection');
        assert.equal(devopsTools.recipeEntityAppInfo, this.intl.t('fs.devops.detail.no_recipe_hint', {app_name: 'Github'}), 'recipes related info is displaying correctly');
        assert.notOk(devopsTools.isEmptyStateRecipeVisible, 'when there is a recipes, empty state img should not render');
        assert.ok(devopsTools.createNewEntityBtnVisible, 'when there is recipes, add button should be visible');
        assert.notOk(devopsTools.newRecipeDisabled, 'when there is recipes less than 20, it shouldn\'t disable the add button');
    })

    test('should disable new button when the recipes reached maximum limit 20', async function (assert) {
        this.server.createList('connection', 1)
        this.server.createList('recipe', 20)
        await renderComponent();
        await devopsTools.recipeTab();
        assert.ok(devopsTools.newRecipeDisabled, 'when the recipes reached 20, should disable the add button');
    })

    test('should open gallery view when you click edit app settings', async function (assert) {
        const spy = sinon.spy();
        this.set('toggleMkpApp', spy);
        await render(hbs`<Admin::DevopsTools::Detail @toggleMkpApp={{toggleMkpApp}} />`);
        await devopsTools.editApp();
        assert.ok(devopsTools.marketPlaceModalVisible, 'marketplace modal should be visible');
    })

    test('should fetch installed applications in error state', async function (assert) {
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

    test('handle the recipe form field update scenario', async function (assert) {
        this.router= this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.clickCreateRecipeManualCard();
        await FormFields.selectSingle('recipeTemplateId', '0');
        await devopsTools.fillRecipeName('new recipe');
        await devopsTools.entityFormSubmit();
        assert.ok(devopsTools.recipesEntityRowText, 'new recipe')
        assert.ok(this.router.transitionTo.calledOnce);
    })

    test('handle the create recipe error handling case', async function (assert) {
        let failureToastrSpy = spyFlashMessage('danger');
        let EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.createList('connection', 1);
        this.server.get('/api/_/devops-platform/recipes/recipe-templates/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.clickCreateRecipeManualCard();
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
            'Expected failure toastr is shown'
        );
    })

    test('Should render all the recipes in Export Recipe modal', async function (assert) {
        this.server.createList('connection', 1);
        this.server.createList('recipe', 20);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.openExportRecipeModal();
        assert.ok(devopsTools.isExportRecipeModalOpen, 'Export recipe modal is opened');
        const listItems = devopsTools.exportRecipesList;
        assert.equal(listItems.length, 20);
        await devopsTools.exportRecipeCancel();
        assert.notOk(devopsTools.isExportRecipeModalOpen, 'Export recipe modal is closed');
    });

    test('should render title, description, info in recipe export modal', async function(assert) {
        this.server.createList('connection', 1);
        this.server.createList('recipe', 20);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.openExportRecipeModal();
        assert.equal(devopsTools.exportRecipeTitle, this.intl.t('fs.devops.export_entity_modal_title', { entity: this.intl.t('fs.devops.recipes') }));
        assert.equal(devopsTools.exportRecipeDescription,
            this.intl.t('fs.devops.exported_will_be_mail_info', { entity: this.intl.t('fs.devops.recipes') })
            + ' '
            + this.intl.t('fs.devops.learn_how_to_export')
        );
        assert.equal(devopsTools.exportRecipeInfo, this.intl.t('fs.devops.warn_exporting_clear_credentials'));
    })

    test('Should select and deselect the recipes in export recipe modal', async function (assert) {
        this.server.createList('connection', 1);
        this.server.createList('recipe', 20);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.openExportRecipeModal();

        assert.equal(devopsTools.exportRecipeSubmitText, this.intl.t('fs.devops.export_entity', { count: 0 }));

        await devopsTools.exportRecipeSelectAll(); // Click on select all checkbox to select the recipes

        assert.ok(devopsTools.exportRecipesList.objectAt(0).isInputChecked);
        assert.ok(devopsTools.exportRecipesList.objectAt(19).isInputChecked);

        assert.equal(devopsTools.exportRecipeSubmitText, this.intl.t('fs.devops.export_button_with_count', { count: 20 }));
        await devopsTools.exportRecipeSelectAll(); // Click on select all checkbox to unselect the recipes
        assert.notOk(devopsTools.exportRecipesList.objectAt(0).isInputChecked);
        assert.notOk(devopsTools.exportRecipesList.objectAt(19).isInputChecked);
        assert.equal(devopsTools.exportRecipeSubmitText, this.intl.t('fs.devops.export_entity', { count: 0 }));

        await devopsTools.exportRecipesList.objectAt(0).inputSelect();
        await devopsTools.exportRecipesList.objectAt(1).inputSelect();
        assert.equal(devopsTools.exportRecipeSubmitText, this.intl.t('fs.devops.export_button_with_count', { count: 2 }));
    });

    test('Should show success toaster message when the recipe export is successful on click of export button', async function (assert) {
        const infoFlash = spyFlashMessage('info');
        this.server.createList('connection', 1);
        this.server.createList('recipe', 20);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.openExportRecipeModal();
        await devopsTools.exportRecipesList.objectAt(0).inputSelect();
        await devopsTools.exportRecipesList.objectAt(1).inputSelect();
        await devopsTools.exportRecipesList.objectAt(3).inputSelect();
        await devopsTools.exportRecipeSubmit();
        assert.notOk(devopsTools.isExportRecipeModalOpen, 'Expect modal to be closed');
        assert.ok(infoFlash.calledOnce, 'Recipes are exported successfully');
    })

    test('Should show error toaster message when the recipe export API fails on click of export button', async function (assert) {
        const dangerFlash = spyFlashMessage('danger');
        const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.post('/api/_/devops-platform/recipes/export', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        this.server.createList('connection', 1);
        this.server.createList('recipe', 20);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.openExportRecipeModal();
        await devopsTools.exportRecipesList.objectAt(0).inputSelect();
        await devopsTools.exportRecipesList.objectAt(1).inputSelect();
        await devopsTools.exportRecipesList.objectAt(3).inputSelect();

        await devopsTools.exportRecipeSubmit();
        assert.ok(dangerFlash.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected failure toaster is shown');
        assert.ok(devopsTools.isExportRecipeModalOpen, 'Expect recipe modal is open');
    })

    test('Should disable the import button if the recipe length has exceeded limit of 20', async function (assert) {
        this.server.createList('connection', 1);
        this.server.createList('recipe', 20);
        await renderComponent();
        await devopsTools.recipeTab();
        assert.ok(devopsTools.importRecipeButtonDisabled, 'Import Button is disabled');
    });

    test('Should render title, description, info in recipe import modal', async function(assert) {
        this.server.createList('connection', 1);
        this.server.createList('recipe', 10);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.openImportRecipeModal();
        assert.ok(devopsTools.isImportRecipeModalOpen, 'Import Recipe Modal is opened');
        assert.equal(devopsTools.importRecipeTitle, this.intl.t('fs.devops.import_entity_modal_title', { entity: this.intl.t('fs.devops.recipes') }));
        assert.equal(devopsTools.importRecipeDescription,
            this.intl.t('fs.devops.imported_entity_modal_description', { entity: this.intl.t('fs.devops.recipes') })
            + ' '
            + this.intl.t('fs.devops.learn_how_to_import')
        );
        assert.equal(devopsTools.importRecipeRemainingFiles, this.intl.t('fs.devops.import_files_help_text', { value: 10 }));
    });

    test('Should show info toaster message when the recipe import is successful on click of import button', async function (assert) {
        const infoFlash = spyFlashMessage('info');
        this.server.createList('connection', 1);
        this.server.createList('recipe', 10);

        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.openImportRecipeModal();
        await devopsTools.addAttachment(ZIP_ATTACHMENT);
        await devopsTools.importRecipeSubmit();

        assert.ok(infoFlash.calledOnce, 'Info toaster is shown');
        assert.notOk(devopsTools.isImportRecipeModalOpen, 'import recipe modal is closed');
    });

    test('Should show error toaster message when the recipe import API fails on click of import button', async function (assert) {
        const dangerFlash = spyFlashMessage('danger');
        const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.post('/api/_/devops-platform/recipes/import', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        this.server.createList('connection', 1);
        this.server.createList('recipe', 10);

        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.openImportRecipeModal();
        await devopsTools.addAttachment(ZIP_ATTACHMENT);
        await devopsTools.importRecipeSubmit();

        assert.ok(dangerFlash.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected failure toaster is shown');
        assert.ok(devopsTools.isImportRecipeModalOpen, 'import recipe modal is open');
    });

    test('it fetches dynamic fields when a recipe template is selected', async function (assert) {
        const successFlash = spyFlashMessage('success');
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.clickCreateRecipeManualCard();
        assert.equal(devopsTools.formBtnText, 't:fs.form.button.save:()')
        await FormFields.selectSingle('recipeTemplateId', '0');
        assert.equal(devopsTools.formBtnText, 't:fs.devops.form.field_create_btn:()')
        await devopsTools.entityFormSubmit();
        assert.ok(successFlash.calledOnce);
      });

      test('help video dropdown should be visible when recipe length is greater than 1', async function (assert) {
        this.server.createList('connection', 1);
        this.server.createList('recipe', 1);
        await renderComponent();
        await devopsTools.recipeTab();
        assert.ok(devopsTools.helpVideoBtn, 'help video button should be visible');
        await FormFields.selectBasicDropdown('help-videos-btn', 'fs.devops.detail.triggers');
        assert.ok(devopsTools.helpVideoContainer, 'help video container should be visible');
      });

      test('help video dropdown should be length 1 if it is connection and not of azure app', async function (assert) {
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.connectionTab();
        assert.ok(devopsTools.helpVideoBtn, 'help video button should be visible');
        await click('[data-test-id="help-videos-btn"] button');
        assert.equal(devopsTools.helpVideoDropdownCount, 1, 'help video dropdown should have length 1');
      });

      test('it throws something went wrong when there is an issue in creating recipe form fields ', async function (assert) {
        const dangerFlash = spyFlashMessage('danger');
        const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.post('/api/_/ws/2/form_fields', () => errorResponses[ERROR_TYPE], +ERROR_TYPE);
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.clickCreateRecipeManualCard();
        await FormFields.selectSingle('recipeTemplateId', '0');
        await devopsTools.entityFormSubmit();
        assert.ok(dangerFlash.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected failure toaster is shown');
      });


      test('it throws error message in banner when duplicate field is present in recipe form field creation ', async function (assert) {
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.post('/api/_/ws/2/form_fields',  () => {
            return {
                errors:[{
                    code: 'duplicate_field',
                    field: 'test'
                }]
            }
        }, +ERROR_TYPE);
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.clickCreateRecipeManualCard();
        await FormFields.selectSingle('recipeTemplateId', '0');
        await devopsTools.entityFormSubmit();
        assert.ok(devopsTools.connectionModal, 'since api fails, modal will be still open');
      });

      test('it shows no fields when check missing field api fails', async function (assert) {
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        this.server.get('/api/_/recipe_template_fields/missing_fields', () => errorResponses[ERROR_TYPE], +ERROR_TYPE);
        this.server.createList('connection', 1);
        await renderComponent();
        await devopsTools.recipeTab();
        await devopsTools.clickCreateRecipeManualCard();
        await FormFields.selectSingle('recipeTemplateId', '0');
        assert.equal(devopsTools.formBtnText, 't:fs.form.button.save:()', 'since api fails it should show save button')
      });

      test('verify new recipe form fields opens from landing page', async function (assert) {
        //eslint-disable-next-line
        let router = this.owner.lookup('router:main');
        router.currentRoute = {
            name: 'admin.devops_tools.show',
            attributes: {
                id: '1'
            },
            queryParams: {
                create: true
            }
        };
        this.sinon = getSinonContext();
        this.sinon.stub(router, 'replaceWith');
        router.setupRouter();
        this.server.createList('connection', 1);
        await renderComponent();
        assert.ok(devopsTools.connectionModal, 'modal should be open');
      })
});
