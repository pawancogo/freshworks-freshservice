import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import {
    ARCHIVAL_URL,
    DEFAULT_TICKET_ARCHIVE_OPTION,
    TICKET_ARCHIVE_AFTER_OPTIONS
} from 'freshservice/constants/admin/data-archival';

// Setups
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

// Sinon
import sinon from "sinon";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// Selectors
import { create, clickable } from 'ember-cli-page-object';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const PAGE = create({
    saveConfig: clickable('[data-test-id=save-config]')
});

const TWO_YEARS = {
    id: '24', // payload passed in months
    position: 3
}

// Render helper function
async function renderComponent() {
    await render(hbs`<Admin::DataArchival
        @model = {{this.model}}
    />`);
}

module('Integration | Component | admin/data-archival', function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        this.setProperties({
            model: {
                archive_ticket_after: DEFAULT_TICKET_ARCHIVE_OPTION
            },
        });
    });

    test('The page loads with the saved config', async function (assert) {

        // Arrange
        let selectedConfig = null,
            defaultConfigText = TICKET_ARCHIVE_AFTER_OPTIONS(this.intl).filter(option => option.id === DEFAULT_TICKET_ARCHIVE_OPTION).name;

        this.set('model', {
            archive_ticket_after: DEFAULT_TICKET_ARCHIVE_OPTION
        });

        // Act
        await renderComponent();

        selectedConfig = await FormFields.getDataForField('archive_ticket_after', true).selected;

        // Assert
        assert.equal(selectedConfig, defaultConfigText, 'Page loaded with saved config');
    });

    test('The page save triggers call with proper payload', async function (assert) {
        // Arrange
        let configSaveSpy = sinon.spy(),
            expectedPayload = {
                archive_ticket_after: TWO_YEARS.id
            },
            sucessFlashSpy = spyFlashMessage('success'),
            expectedMsg = this.intl.t('fs.module_admin.data_archival.archival_success');

        this.server.put('/api/_/' + ARCHIVAL_URL, (schema, request) => configSaveSpy(JSON.parse(request.requestBody)));

        // Act
        await renderComponent();
        await FormFields.selectSingle('archive_ticket_after', TWO_YEARS.position);
        await PAGE.saveConfig();

        // Assert
        assert.ok(await configSaveSpy.calledWith(expectedPayload), 'Config saved successfully');
        assert.ok(await sucessFlashSpy.calledWith(expectedMsg), 'Success messge displayed');
    });
});
