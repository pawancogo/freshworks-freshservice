import {
  create,
  isVisible,
  clickable,
  collection,
  text,
  hasClass
} from 'ember-cli-page-object';

export default create({
  title: text('[data-test-id="page-title"]'),
  subtitle: text('[data-test-id="page-subtitle"]'),
  emptyDkimConfigsMsg: text('[data-test-id="no-dkim-configs-msg"]'),
  dkimConfigs: collection('[data-test-id^="dkim-config-item-"]', {
    emailDomain: text('[data-test-id^="email-domain-"]'),
    isGetStartedVisible: isVisible('[data-test-id^="get-started-"]'),
    clickGetStarted: clickable('[data-test-id^="get-started-"]'),
    isAccordion: hasClass('ui-accordion-item', this),
    isAccordionExpanded: hasClass('ui-accordion-item-expanded', this),
    toggleAccordion: clickable('[data-test-id^=accordion-header-]'),
    status: text('[data-test-id^="config-status-"]'),
    records: collection('[data-test-id^="dkim-record-table-"] tbody tr', {
      cells: collection('td', {
        isVerified: hasClass('record-verified', this),
      }),
    }),
    isRemoveRecordBtnVisible: isVisible('[data-test-id^="remove-record-btn-"]'),
    isVerifyRecordBtnVisible: isVisible('[data-test-id^="verify-btn-"]'),
    removeRecords: clickable('[data-test-id^="remove-record-btn-"]'),
    removeRecordsConfirmationModal: {
      scope: '.dkim-remove-modal',
      confirm: clickable('button.remove'),
      resetScope: true,
    },
    verifyRecords: clickable('[data-test-id^="verify-btn-"]'),
    isVerificationUnsuccessfulBannerVisible: isVisible('[data-test-id^="verification-unsuccessful-banner-"]')
  })
});
