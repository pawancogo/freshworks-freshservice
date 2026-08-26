import { clickable, create, isPresent, collection } from 'ember-cli-page-object';
import ClientImport from 'freshservice/tests/pages/components/module-clients/client-import';

const clientIdCell = '.client-id-cell';
const importBtnList = '.import-action-btn';
const importBtnItem = '.import-action-btn.btn-list-item';
const exportBtnList = '[data-test-id="export-fields-btn"] .btn';
const exportBtnItem = '[data-test-id="export-fields-btn"] .btn-list-item';

export default create({
	clientIdCellIsPresent: isPresent(clientIdCell),
    clickImportMenu: clickable(importBtnList),
    importMenuItems: collection(importBtnItem, {
        clickItem: clickable(),
    }),
    importModal: ClientImport,
    clickExportMenu: clickable(exportBtnList),
    exportMenuItems: collection(exportBtnItem, {
        clickItem: clickable(),
    }),
});
