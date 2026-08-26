import { inject as service } from '@ember/service';
import Model, { attr, hasMany, belongsTo } from '@ember-data/model';
import { memberAction } from 'ember-api-actions';
import { fragment } from 'ember-data-model-fragments/attributes';
import { validator, buildValidations } from 'ember-cp-validations';
import { STATUS_PAGE_IMAGE_SUPPORTED_TYPES, TEXT_FIELD_MAX_LENGTH } from 'freshservice/constants/admin/status-page/common';
import { getStatusPageUrl } from 'freshservice/utils/modules/status-page/common';

// Supporting only length of 8 for TLD
const URL_REGEX = /^(?!-)[A-Za-z0-9-]+([-.]{1}[a-z0-9]+)*\.[A-Za-z]{2,8}$/;

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', {
				presence: true,
				ignoreBlank: true,
				messageKey: 'fs.validation.required'
			}),
			validator('length', {
				max: TEXT_FIELD_MAX_LENGTH
			}),
		]
	},
	domain: {
		validators: [
			validator('presence', true),
			validator('length', {
				min: 3,
				max: 50
			}),
			validator('domain-validator')
		]
	},
	customDomain: validator('format', {
		messageKey: 'fs.validation.invalid_link',
		allowBlank: true,
		type: 'url',
		regex: URL_REGEX
	}),
	logo: validator('attachment', {
		supportedTypes: STATUS_PAGE_IMAGE_SUPPORTED_TYPES,
		sizeLimit: 5 * 1024 * 1024, // 5 MB
		messageKeys: {
			invalidTypeError: 'fs.validation.invalid_image_format'
		}
	}),
	favicon: validator('attachment', {
		supportedTypes: STATUS_PAGE_IMAGE_SUPPORTED_TYPES,
		sizeLimit: 5 * 1024 * 1024, // 5 MB
		messageKeys: {
			invalidTypeError: 'fs.validation.invalid_image_format'
		}
	})
});

export default class StatusPageModel extends Model.extend(Validations) {

	@service currentAccount;

	/**
	 * @description: Name of the status page
	 * @type: String
	 */
	@attr('string') name;
	/**
	 * @description: Domain of the status page
	 * @type: String
	 */
	@attr('string') domain;
	/**
	 * @description: Custom domain of the status page
	 * @type: String
	 */
	@attr('string') customDomain;
	/**
	 * @description: flag to enable or disable the status page
	 * @type: Boolean
	 */
	@attr('boolean') disabled;
	/**
	 * @description: type of status page - public or private
	 * @type: Boolean
	 */
	@attr('boolean') private;

	/**
	 * @description: Logo of the status page
	 * @type: object
	 */
	@belongsTo('status-attachment') logo;

	/**
	 * @description: favicon of the status page
	 * @type: object
	 */
	@belongsTo('status-attachment') favicon;

	/**
	 * @description: Email config of the status page
	 * @type: Object
	 */
	@belongsTo('email-config') emailConfig;


	/**
	 * @description: Account of the status page
	 * @type: Object
	 */
	@fragment('fragments/status-page/account') account;
	/**
	 * @description: Settings of the status page
	 * @type: Object
	 */
	@fragment('fragments/status-page/settings', {
		defaultValue() {
			return {};
		}
	}) settings;
	/**
	 * @description: Components contains Groups and Services of the status page
	 * @type: Array
	 */
	@hasMany('service-component', { polymorphic: true, inverse: 'statusPage' }) components;

	@hasMany('status-incident', { inverse: 'statusPage' }) incidents;

	@hasMany('status-maintenance', { inverse: 'statusPage' }) maintenances;

	@hasMany('status-page/disruption-status') incidentsUpdateStatuses;

	@hasMany('status-page/disruption-status') maintenancesUpdateStatuses;

	@hasMany('status-page/disruption-status') disruptionStatuses;

	@hasMany('status-page/limit') statusesLimits;

	get publicURL() {
		return getStatusPageUrl(this, this.currentAccount, true);
	}
	
	get publicURLDomain() {
		return this.publicURL?.replace(/^https?:\/\//i, '');
	}

	get statusPageUrl() {
		return getStatusPageUrl(this, this.currentAccount);
	}

	get emailConfigId() {
		return this.emailConfig.get('id');
	}

	set emailConfigId(id) {
		this.emailConfig = this.store.peekRecord('email-config', id);
	}

	replyToMemberActionsBefore(attributes) {
		return {
			email: this.settings.get('reply_email.draft_email'),
			...attributes
		};
	}

	replyToMemberActionsAfter(response) {
		const { reply_email } = response;
		// when reply email is verified
		if(!reply_email.draft_email) {
			reply_email.draft_email = reply_email.verified_email;
		}
		this.store.pushPayload({
			'status-page': {
				id: this.id,
				settings: {
					reply_email
				}
			},
		});
	}

	updateServiceComponents = memberAction({
		'path': 'service-components',
		'type': 'POST',
		'urlType': 'findRecord',
		before(attributes) {
			return {
				service_components: attributes.components
			}
		}
	});

	updateDisruptionStatuses = memberAction({
		path: 'disruption-statuses',
		type: 'POST',
		urlType: 'updateRecord',
		before(attributes) {
			const formattedStatuses = attributes.map((item) => {
				item.id = item.id ? Number(item.id) : null;
				return item;
			});
			return formattedStatuses;
		}
	});

	getCustomDomainStatus = memberAction({
		'path': 'custom-domain/status',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	getStatusPages = memberAction({
		'path': '',
		'type': 'GET',
		'urlType': 'findAll'
	});

	verifyReplyToEmail = memberAction({
		'path': 'reply-email/verify',
		'type': 'PUT',
		'urlType': 'findRecord',
		before(attributes) {
			return this.replyToMemberActionsBefore(attributes);
		},
		after(response) {
			this.replyToMemberActionsAfter(response);
		}
	});

	resendReplyToVerificationEmail = memberAction({
		'path': 'reply-email/resend-verification',
		'type': 'PUT',
		'urlType': 'findRecord'
	});

	getReplyToEmailStatus = memberAction({
		'path': 'reply-email/status',
		'type': 'GET',
		'urlType': 'findRecord',
		before(attributes) {
			return this.replyToMemberActionsBefore(attributes);
		},
		after(response) {
			this.replyToMemberActionsAfter(response);
		}
	});
}
