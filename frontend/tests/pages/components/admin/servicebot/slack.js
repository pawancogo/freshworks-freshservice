import {
  create, isVisible, clickable, text
} from 'ember-cli-page-object';

const SELECTORS = {
	'HOW_TO_INSTALL': '[data-test-id="how_to_install"]',
    'install_steps': '[data-test-id="how-to-install-container"]'
};

export default create({
	installPage: {
		isHowToInstallTabVisible: isVisible(SELECTORS.HOW_TO_INSTALL),
        clickHowToInstallTab: clickable(SELECTORS.HOW_TO_INSTALL),
        installSteps: text(SELECTORS.install_steps)
	}
});
