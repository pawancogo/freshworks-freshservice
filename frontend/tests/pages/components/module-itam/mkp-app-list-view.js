import {
    create,
    isVisible,
    clickable
} from 'ember-cli-page-object';


const SELECTORS = {
    mkpAppInstallBtn: '[data-test-id="mkp-app-install-btn"]',
    sidePane: '.cm-app-gallery-view',
    closeSidePane: '[data-test-id="ember-modal-close"]'
}

export default create({
    installBtn: clickable(SELECTORS.mkpAppInstallBtn),
    isSidePaneVisible: isVisible(SELECTORS.sidePane),
    closeSidePane: clickable(SELECTORS.closeSidePane)
})
