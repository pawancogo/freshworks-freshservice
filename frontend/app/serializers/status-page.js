import { inject as service } from '@ember/service';
import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import {
	getDomainName,
	getStatusPageDomainSuffix,
} from 'freshservice/utils/status-page/create';
import ServiceComponentAdapter from 'freshservice/adapters/service-component';
import StatusIncidentAdapter from 'freshservice/adapters/status-incident';
import {
	DEFAULT_THEME,
	PREVIOUS_DEFAULT_INACCESSIBLE_THEME,
	COLOR_THEME_VARIABLES,
	NON_COLOR_THEME_VARIABLES,
} from 'freshservice/constants/admin/status-page/common';

export default class StatusPageSerializer extends ApplicationSerializer.extend(
	EmbeddedRecordsMixin
) {
	attrs = {
		components: {
			serialize: 'records',
			deserialize: 'records',
		},
		favicon: {
			serialize: 'records',
			deserialize: 'records',
		},
		logo: {
			serialize: 'records',
			deserialize: 'records',
		},
		emailConfig: {
			serialize: 'id',
			deserialize: 'records',
		},
	};

	@service currentAccount;

	removeIsOptionalAttr(links) {
		links.forEach((link) => {
			delete link.is_optional;
		});
	}

	LINK_FRAGMENTS = ['headers', 'footers', 'social_links'];

	STATUS_PAGE_ARGS_FLAG_MAP = {};

	/**
	 * Normalize status-page brand identity theme tokens.
	 *
	 * If all color variables in the incoming `brandIdentity` match the
	 * `PREVIOUS_DEFAULT_INACCESSIBLE_THEME`, this method migrates the palette to
	 * the accessible `DEFAULT_THEME` while preserving non-color variables from
	 * the input (falling back to `DEFAULT_THEME` when absent).
	 *
	 * When the color palette does not match the legacy defaults, the original
	 * `brandIdentity` is returned unchanged.
	 *
	 * @param {Record<string, string>} brandIdentity - Raw brand-identity tokens
	 * received from the backend. Keys correspond to entries in
	 * `COLOR_THEME_VARIABLES` and `NON_COLOR_THEME_VARIABLES`.
	 * @returns {Record<string, string>} Normalized theme tokens safe for
	 * rendering and persistence.
	 */
	normalizeBrandIdentity(brandIdentity) {
		const isThemeColorsSameAsPreviousDefault = COLOR_THEME_VARIABLES.every(
			(variable) =>
				brandIdentity[variable]?.toLowerCase() ===
				PREVIOUS_DEFAULT_INACCESSIBLE_THEME[variable]?.toLowerCase()
		);

		if (isThemeColorsSameAsPreviousDefault) {
			const nonColorThemeVariables = NON_COLOR_THEME_VARIABLES.reduce(
				(acc, variable) => {
					acc[variable] = brandIdentity[variable] || DEFAULT_THEME[variable];
					return acc;
				},
				{}
			);

			return {
				...DEFAULT_THEME,
				...nonColorThemeVariables,
			};
		}
		return brandIdentity;
	}

	// Since we are sending whole domain url to the backend api, we are adding domain suffix at the end of the domain
	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		const domain = snapshot.attr('domain');
		const fullDomain = this.currentAccount.full_domain;

		Object.keys(this.STATUS_PAGE_ARGS_FLAG_MAP).forEach((flag) => {
			if (
				!this.currentAccount.hasTempFeature(flag) &&
				json.settings &&
				typeof json.settings === 'object'
			) {
				this.STATUS_PAGE_ARGS_FLAG_MAP[flag].forEach((arg) => {
					delete json.settings[arg];
				});
			}
		});

		// When status page type is updated, send only private attribute
		if (snapshot.adapterOptions?.onlyPrivate) {
			return { private: json.private };
		}
		// When adapterOptions.updateCustomDomain is true, send only the custom domain data
		if (snapshot.adapterOptions?.updateCustomDomain) {
			return { custom_domain: json.custom_domain };
		}

		// Adding 'status.freshservice.com' suffix to domain
		if (domain) {
			json.domain = `${domain}.${getStatusPageDomainSuffix(fullDomain)}`;
		}

		if (snapshot.adapterOptions?.statusPageUpdate) {
			const faviconId = json.favicon ? json.favicon.id : null;
			const logoId = json.logo ? json.logo.id : null;

			// BE always expects only id to be sent in the favicon and logo. If id is not present then we send null value
			json.favicon = { id: faviconId };
			json.logo = { id: logoId };

			if (!json.custom_domain && json.settings?.custom_domain_settings) {
				delete json.settings.custom_domain_settings;
			}
		} else {
			delete json.logo;
			delete json.favicon;
			delete json.email_config_id;
		}

		if (snapshot.adapterOptions?.excludeComponents) {
			delete json.components;
		}

		// As login policy details are saved from fresh-id portal only, remove login policy if present
		if (json.settings && typeof json.settings === 'object') {
			delete json.settings.login_policy;
			//remove optional attribute from link fragments
			this.LINK_FRAGMENTS.forEach((linkFragmentName) => {
				const linkFragmentArr = json.settings[linkFragmentName];
				if (linkFragmentArr?.length) {
					this.removeIsOptionalAttr(linkFragmentArr);
				}
			});

			//remove invalid header links
			const headers = json.settings.headers;
			json.settings.headers = headers?.filter(
				(header) => header.label && header.url
			);
		}

		if (json.settings?.reply_email) {
			const replyEmail = json.settings.reply_email;
			if (!replyEmail.draft_email) {
				replyEmail.draft_email = replyEmail.verified_email;
			}
			delete replyEmail.verified_email;
			delete replyEmail.verified_type;
		}

		return json;
	}

	// In the status-page create/customizations form, we need domain without suffix
	normalize(store, fieldHash) {
		// removing 'status.freshservice.com' suffix from domain
		fieldHash.domain = getDomainName(fieldHash.domain);

		const statusPageLinks = {
			components: ServiceComponentAdapter.prototype.pathForType(),
			incidents: StatusIncidentAdapter.prototype.pathForType(),
			incidentsUpdateStatuses: this.getUpdateStatusesLink(false),
			maintenancesUpdateStatuses: this.getUpdateStatusesLink(true),
			disruptionStatuses: 'disruption-statuses',
			statusesLimits: 'disruption-statuses/quotas',
		};
		// Adds links to the `statusPage` object based on the provided `pathForLinks` mapping.
		this.addLinks(fieldHash, statusPageLinks);

		// we receive favicon as empty object {} from BE, if favicon does not exist
		if (!fieldHash.favicon?.id) {
			fieldHash.favicon = null;
		}

		// mapping status-page email_config to itildesk email_config model
		// replacing email_config `reply_email` with `from_email` as `email-config` model supports reply_email only
		if (fieldHash.email_config) {
			fieldHash.email_config.reply_email = fieldHash.email_config.from_email;
			delete fieldHash.email_config.from_email;
		}

		if (fieldHash.settings) {
			const replyEmail = fieldHash.settings.reply_email;
			if (!replyEmail.draft_email) {
				replyEmail.draft_email = replyEmail.verified_email;
			}
		}

		// we receive logo as empty object {} from BE, if logo does not exist
		if (!fieldHash.logo?.id) {
			fieldHash.logo = null;
		}

		//add is_optional to headers
		if (fieldHash.settings) {
			if (fieldHash.settings?.headers?.length) {
				fieldHash.settings.headers[0].is_optional = true;
			} else {
				fieldHash.settings.headers = [{ is_optional: true }];
			}

			if (fieldHash.settings?.brand_identity) {
				fieldHash.settings.brand_identity = this.normalizeBrandIdentity(
					fieldHash.settings.brand_identity
				);
			}
		}

		return super.normalize(store, fieldHash);
	}

	getUpdateStatusesLink(isMaintenance) {
		return `disruption-statuses?type=${
			isMaintenance ? 'Maintenance' : 'Incident'
		}`;
	}

	addLinks(statusPage, pathForLinks) {
		!statusPage.links && (statusPage.links = {});
		for (const [key, value] of Object.entries(pathForLinks)) {
			statusPage.links[key] = value;
		}
		return statusPage;
	}
	serializeHasMany(/** arguments */) {
		super.serializeHasMany(...arguments, true);
	}
}
