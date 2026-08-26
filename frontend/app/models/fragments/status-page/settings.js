import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { buildValidations, validator } from 'ember-cp-validations';
import { fragment, fragmentArray } from 'ember-data-model-fragments/attributes';
import {
	MAX_EMAIL_DOMAINS,
	EMAIL_DOMAIN_ERRORS,
	MIN_EMAIL_DOMAINS
} from 'freshservice/constants/admin/status-page/security-settings';

const Validations = buildValidations({
	ip_ranges: validator('has-many'),
	internal_email_domains: validator('domains-list-validator', {
		minLength(model) {
			return model.get('restrict_to_internal_users') ? MIN_EMAIL_DOMAINS : 0;
		},
		maxLength: MAX_EMAIL_DOMAINS,
		messageKeys: {
			minLimit: EMAIL_DOMAIN_ERRORS.MIN_LIMIT,
			invalidFormat: EMAIL_DOMAIN_ERRORS.INVALID_FORMAT,
			maxLimit: EMAIL_DOMAIN_ERRORS.MAX_LIMIT
		},
		domainsLabelKey: 'fs.status_page.security_settings.email_domains.errors.email_domains',
		dependentKeys: [
			'model.restrict_to_internal_users',
			'model.internal_email_domains'
		]
	})
});

/**
 * StatusPage - status-page model -> settings
 */
export default class StatusPageSettingsFragment extends Fragment.extend(Validations) {
	@attr('string') description;

	@attr('string') google_analytics_tracking_id;

	@attr('string') top_status_message;

	@attr('boolean') show_rss;

	@attr('boolean') show_email_unsubscribe;

	@attr('boolean', {
		defaultValue() {
			return false;
		}
	}) show_title;

	@attr('string') copyright_disclaimer;

	@attr('string') home_page_url;

	@attr('boolean', {
		defaultValue() {
			return false;
		}
	}) restrict_to_internal_users;

	@attr('array', {
		isArray: true,
		allowNull: true
	}) internal_email_domains;

	@fragment('fragments/status-page/custom-domain') custom_domain_settings;

	@fragment('fragments/login-policy') login_policy;

	@fragment('fragments/status-page/support') support;

	@fragment('fragments/status-page/brand-identity') brand_identity;

	@fragment('fragments/status-page/seo-meta') seo_meta;

	@fragment('fragments/status-page/reply-email') reply_email;

	@fragmentArray('fragments/ip-range') ip_ranges;

	@fragmentArray('fragments/link') footers;

	@fragmentArray('fragments/link') headers;

	@fragmentArray('fragments/link') social_links;

}
