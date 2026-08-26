import { clickable, create, isPresent } from 'ember-cli-page-object';
import ClientImport from 'freshservice/tests/pages/components/module-clients/client-import';

const exportLocationsBtn = '[data-test-id="export-locations-btn"]';
const importLocationsBtn = '[data-test-id="import-locations-btn"]';

export default create({
    isExportPresent: isPresent(exportLocationsBtn),
    clickExportBtn: clickable(exportLocationsBtn),
    isImportPresent: isPresent(importLocationsBtn),
    clickImportBtn: clickable(importLocationsBtn),
    importModal: ClientImport
})