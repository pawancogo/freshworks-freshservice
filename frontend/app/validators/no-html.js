import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';
import { isEmpty } from '@ember/utils';

const HTML_REGEX =
	/<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>|<img\b[^<]*(?:(?!<\/img>)<[^<]*)*>|<style\b[^<]*(?:(?!<\/style>)<[^<]*)*<\/style>|<iframe\b[^<]*(?:(?!<\/iframe>)<[^<]*)*<\/iframe>/gi;

@classic
export default class NoHtmlValidator extends BaseValidator {
	@service intl;

	validate(value, options) {
		if (isEmpty(value)) {
			return true;
		}

		const decodedValue = decodeURIComponent(value);
		if (HTML_REGEX.test(decodedValue)) {
			return this.intl.t(options.messageKey || 'fs.validation.no_html');
		}
		const parsedString = new DOMParser().parseFromString(
			decodedValue,
			'text/html'
		);
		// If the parsed document contains any elements, it's considered invalid
		const hasHtmlContent = parsedString.body.children.length > 0;

		if (hasHtmlContent) {
			return this.intl.t(options.messageKey || 'fs.validation.no_html');
		}

		return true;
	}
}
