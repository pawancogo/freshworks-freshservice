import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import * as commonUtils from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import FailedItemsPage from 'freshservice/tests/pages/components/ui-components/bulk-actions/failed-items';

const MOCK_DATA = {
    bulkSelectedItems: [{
        displayId: 23,
        humanDisplayId: "INC-23",
        subject: "subject1",
        statusName: "DRAFT"
    }, {
        displayId: 24,
        humanDisplayId: "INC-24",
        subject: "subject2",
        statusName: "SENT BACK"
    }, {
        displayId: 25,
        humanDisplayId: "INC-25",
        subject: "subject3",
        statusName: "PENDING"
    }],
    bulkFailedItemsInfo: [{
        ids: [23, 24],
        code: "failed_items"
    }, {
        ids: [25],
        code: "violated_business_rules"
    }]
}

module('Integration | Component | ui-components | bulk-actions | failed-items', function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(async function () {
        setProperties(this, {
            sinon: getSinonContext()
        })
    });

    hooks.afterEach(async function () {
        this.sinon.restore();
    });

    test('Should render modal with provided failed items', async function (assert) {
        setProperties(this, {
            module: MODULE_CONFIG.module,
            bulkFailedItemsInfo: MOCK_DATA.bulkFailedItemsInfo,
            bulkSelectedItems: MOCK_DATA.bulkSelectedItems,
            toggleModal: this.sinon.spy(),
        });

        await render(hbs`
			<UiComponents::BulkActions::FailedItems
                @module={{this.module}}
                @bulkFailedItemsInfo={{this.bulkFailedItemsInfo}}
                @toggleModal={{this.toggleModal}}
                @bulkSelectedItems={{this.bulkSelectedItems}}
			/>
		`);

        //modal title
        assert.ok(FailedItemsPage.isModalTitleVisible);
        assert.equal(
            FailedItemsPage.modalTitleText,
            this.intl.t("fs.bulk_actions.failed_items_title", { module: this.intl.t("fs.modules." + MODULE_CONFIG.modulePlural) })
        );

        //1st error list
        assert.equal(
            FailedItemsPage.errorHeadings.objectAt(0).text,
            this.intl.t(`fs.bulk_actions.error_heading.${MOCK_DATA.bulkFailedItemsInfo[0].code}`),
        );
        assert.equal(
            FailedItemsPage.failedItemBtnLinks.objectAt(0).detail,
            `${MOCK_DATA.bulkSelectedItems[0].subject} #${MOCK_DATA.bulkSelectedItems[0].humanDisplayId}`
        )
        assert.equal(
            FailedItemsPage.failedItemBtnLinks.objectAt(1).detail,
            `${MOCK_DATA.bulkSelectedItems[1].subject} #${MOCK_DATA.bulkSelectedItems[1].humanDisplayId}`
        )

        //2nd error list
        assert.equal(
            FailedItemsPage.errorHeadings.objectAt(1).text,
            this.intl.t(`fs.bulk_actions.error_heading.${MOCK_DATA.bulkFailedItemsInfo[1].code}`)
        );
        assert.equal(
            FailedItemsPage.failedItemBtnLinks.objectAt(2).detail,
            `${MOCK_DATA.bulkSelectedItems[2].subject} #${MOCK_DATA.bulkSelectedItems[2].humanDisplayId}`
        )
    });

    test("Should open proper url on failed item click", async function (assert) {
        console.log('commonUtils', commonUtils);
        this.sinon.stub(commonUtils, "openUrl");
        setProperties(this, {
            module: MODULE_CONFIG.module,
            bulkFailedItemsInfo: MOCK_DATA.bulkFailedItemsInfo,
            bulkSelectedItems: MOCK_DATA.bulkSelectedItems,
            toggleModal: this.sinon.spy()
        });

        await render(hbs`
            <UiComponents::BulkActions::FailedItems
                @module={{this.module}}
                @bulkFailedItemsInfo={{this.bulkFailedItemsInfo}}
                @toggleModal={{this.toggleModal}}
                @bulkSelectedItems={{this.bulkSelectedItems}}
            />
		`);

        await FailedItemsPage.failedItemBtnLinks.objectAt(0).click();

        assert.ok(
            commonUtils.openUrl.calledWith(
                `helpdesk/${MODULE_CONFIG.modulePlural}/${MOCK_DATA.bulkSelectedItems[0].displayId}`, 0, true
            )
        );
    })
});
