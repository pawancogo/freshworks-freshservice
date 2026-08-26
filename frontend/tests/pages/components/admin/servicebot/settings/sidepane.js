import {
	create, isVisible, text, clickable, isHidden, attribute
} from 'ember-cli-page-object';

export default create({
  customizeContainer: {
    scope: '[data-test-id="customizebot-container"]',
    isVisible: isVisible(),
    title: text('.info-title'),
    description: text('.info-desc'),
    howToCustomize: text('[data-test-id="servicebot-how-to-customize-link"]'),
    buttonText: text('.btn.info-button'),
    customizeNowBtn: {
      scope: '.btn.info-button',
      isHidden: isHidden(),
    }
  },
  announcementContainer: {
    scope: '[data-test-id="announcement-container"]',
    isVisible: isVisible(),
    title: text('.info-title'),
    description: text('.info-desc'),
    howToCustomize: text('.link-text.info-button'),
    buttonText: text('.btn'),
    clickAnnouncementBtn: clickable('[data-test-id="announcement-button"]'),
  },
  exploreAppsContainer: {
    scope: '[data-test-id="exploreApp-container"]',
    isVisible: isVisible(),
    title: text('.info-title'),
    description: text('.info-desc'),
    buttonText: text('.btn'),
    exploreAppsLink: attribute('href', '.btn.info-button'),
  },
  isAnnouncementModalVisible: isVisible('[data-test-id="announcement-form"]')
});

