import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';
import { buildValidations, validator } from 'ember-cp-validations';
import { alias } from 'macro-decorators';


const Validations = buildValidations({
	from: [
		validator('presence', true),
		validator('custom-email', {
			multiple: false,
			type: 'email',
			allowNonTld: true,
		})
	],
	subject: validator('presence', true),
	body: validator('presence', {
		presence: true,
		dependentKeys: ['model.bodyHtml', 'model.bodyText'],
	}),
});

export default class EmailSamplePayloadMapping extends Fragment.extend(Validations) {
	/**
	 * @description:  Email Payload From field
	 * @type: String
	 */
	@attr('string', { defaultValue: '' }) from;

	/**
	 * @description:  Email Payload  Subject field
	 * @type: String
	 */
	@attr('string', { defaultValue: '' }) subject;

	/**
	 * @description: Email Payload Body(Text) field
	 * @type: String
	 */
	@attr('string', { defaultValue: '' }) body_text;

	/**
	 * @description: Email Payload Body(HTML Code) field
	 * @type: String
	 */
	@attr('string', { defaultValue: '' }) body_html;


	@alias('body_html') bodyHtml;
	@alias('body_text') bodyText;

	/**
	 * Returns a boolean indicating whether the email payload is filled.
	 *
	 * @return {Boolean} true if the email payload is filled, false otherwise
	 */

	get body() {
		return this.bodyText || this.bodyHtml;
	}

	get isEmailSamplePayloadFilled() {
		return Boolean(this.from && this.subject && (this.bodyHtml || this.bodyText));
	}
}
