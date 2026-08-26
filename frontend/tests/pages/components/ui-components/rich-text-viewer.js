import { create } from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

export default create({
	scope: '[data-test-id="rich-text-content"]',
	content: getter(function(){
		return document.querySelector(this.scope)?.innerHTML.trim();
	})
});
