import { create, text, isPresent, clickable } from "ember-cli-page-object";

export default create({
	spam: {
		text: text('[data-test-id="spam-button"]'),
		isSpamBtnPresent: isPresent('[data-test-id="spam-button"]'),
		actions: {
			click: clickable('[data-test-id="spam-button"]')
		}
	},
	notSpam: {
		text: text('[data-test-id="unspam-button"]'),
		isNotSpamBtnPresent: isPresent('[data-test-id="unspam-button"]'),
		actions: {
			click: clickable('[data-test-id="unspam-button"]')
		}
	}
});
