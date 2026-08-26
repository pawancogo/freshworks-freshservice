import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';

import { WILDCARD_EMAIL_DOMAIN_REGEX } from 'freshservice/constants/common/regex';

/**
 * @description This component is used to render email domains section
 * @param statusPage<Object> status-page model
 * @param showErrorMessage<Boolean> flag to show validation errors
 */
export default class AdminStatusPageSecuritySettingsEmailDomainsComponent extends Component {
	@reads('args.statusPage') statusPage;
	@reads('args.statusPage.settings.restrict_to_internal_users') restrictToInternalUsers;
	@reads('args.statusPage.private') isPrivateStatusPage;

	@tracked displayDomains;

	// Constructor-time snapshot used only for shouldShowDomainRemovalWarning.
	_initialInternalDomains = [];

	fieldMap = { value: 'value' };

	get validationConfig() {
		return { validationRule: WILDCARD_EMAIL_DOMAIN_REGEX };
	}

	constructor() {
		super(...arguments);
		const modelDomains = this.statusPage?.settings?.get('internal_email_domains');
		this._initialInternalDomains = [...(modelDomains || [])];
		this.displayDomains = this._initialInternalDomains.map((domain) => ({ value: domain, isValid: true }));
	}

	get shouldShowDomainRemovalWarning() {
		if (!this._initialInternalDomains.length) return false;
		const currentDomains = this.statusPage?.settings?.get('internal_email_domains') || [];
		return this._initialInternalDomains.some((domain) => !currentDomains.includes(domain));
	}

	/**
	 * Returns normalized validation state for internal email domains.
	 * Extracts message with fallback and ensures consistent UI format.
	 */
	get domainValidationObject() {
		const validation = this.statusPage?.settings?.get(
			'validations.attrs.internal_email_domains'
		);
		if (!validation) {
			return { isInvalid: false, message: null };
		}
		const message = validation.message ?? validation.messages?.[0] ?? null;
		return {
			isInvalid: !validation.isValid,
			message
		};
	}

	get shouldShowDomainValidationError() {
		const hasInvalidEntry = this.displayDomains?.some(({ isValid }) => !isValid) ?? false;
		return hasInvalidEntry || (this.domainValidationObject.isInvalid && this.args.showErrorMessage);
	}

	@action
	onInternalEmailDomainsUpdate(domainList, newListValues) {
		this.displayDomains = newListValues.map(({ value, isValid }) => ({ value, isValid }));
		this._syncEmailDomainsToModel(newListValues.map(({ value }) => value));
	}

	/**
	 * Sets internal_email_domains on the settings fragment, restoring the canonical
	 * reference when the user reverts to the saved state so hasDirtyAttributes resets.
	 *
	 * ember-data tracks @attr('array') by reference (===). Setting a new array with the
	 * same values still marks the attr dirty. To clear dirty state on revert, we must
	 * restore the exact canonical reference that ember-data holds internally.
	 *
	 * changedAttributes() gives { attr: [canonicalRef, currentRef] } for dirty attrs.
	 * When the attr is clean, get() returns the canonical directly.
	 */
	_syncEmailDomainsToModel(newValues) {
		const changedAttrs = this.statusPage.settings?.changedAttributes() || {};

		// [0] = canonical (server-saved) ref; [1] = current dirty value
		const canonicalRef = changedAttrs.internal_email_domains
			? changedAttrs.internal_email_domains[0]
			: this.statusPage.settings?.get('internal_email_domains');

		const canonicalValues = canonicalRef || [];
		const matchesCanonical =
			newValues.length === canonicalValues.length &&
			newValues.every((value, i) => value === canonicalValues[i]);

		// Restore canonical ref on match so ember-data sees ref equality → not dirty
		this.statusPage.settings.set(
			'internal_email_domains',
			matchesCanonical ? canonicalRef : newValues
		);
	}
}
