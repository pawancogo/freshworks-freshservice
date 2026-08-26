import {
	create,
	isVisible,
	clickable,
	text,
	attribute,
} from 'ember-cli-page-object';

export default create({
	scope: '[data-test-id=tn-section]',
	trialExpiringMsg: text('[data-test-id=tn-expiring-msg]'),
	trialExpiredMsg: text('[data-test-id=tn-expired-msg]'),
	email: text('[data-test-id=tn-email]'),
	phone: text('[data-test-id=tn-phone]'),
	planLinkTestId: '[data-test-id=tn-plan-link]',
	planLinkTarget: attribute('target', '[data-test-id=tn-plan-link]'),
	isPlanLinkVisible: isVisible('[data-test-id=tn-plan-link]'),
	clickPlanLink: clickable('[data-test-id=tn-plan-link]'),
	isChatBtnVisible: isVisible('[data-test-id=tn-chat-btn]'),
	clickChatBtn: clickable('[data-test-id=tn-chat-btn]')
});
