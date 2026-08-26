import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import {
	REACT_COMPONENTS_MAP,
	LIFECYCLE_EVENTS,
} from 'freshservice/constants/react/render-component-map';

/**
 * @class TemplateSelectComponent
 *
 * @description
 * This Ember component wraps the logic for rendering a React-based template selector.
 * It handles loading state management, permission checks, and lifecycle communication
 * between Ember and the embedded React component.
 *
 * It exposes a minimal API to parent components via `@onSelectChange`, allowing reuse
 * across different contexts (e.g., Incident form, Maintenance form) with different models.
 *
 * Handles:
 * - React component loading spinner
 * - DOM display control (show/hide React container)
 * - Permission check for status page config management
 * - Emitting selected template back to parent context
 *
 * @example Usage in a template (e.g., incident form):
 *
 * <AppComponents::StatusPage::Templates::TemplateSelect
 *   @statusPage={{this.args.statusPage}}
 *   @onSelectChange={{this.handleTemplateChange}}
 * />
 *
 * @service currentUser - Injected service to access user permissions.
 * @service currentAccount - Injected service to access account information.
 * @tracked isComponentLoading - Triggers loading state spinner.
 */
export default class TemplateSelectComponent extends Component {
	@service currentUser;
	@service currentAccount;

	@tracked isComponentLoading = true;
	@reads('args.statusPage') statusPage;

	/**
	 * Maps to the correct React component configuration for the selector panel.
	 * Reads values from a centralized `REACT_COMPONENTS_MAP`.
	 */
	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP.statusPage.templates_selector_panel;
	}

	/**
	 * Returns true if the current user has permission to manage status page configs.
	 * hasAbility returns the length of the privileges array,
	 */
	get hasStatusPageManagePermission() {
		return Boolean(this.currentUser.hasAbility('manage_status_page_configs'));
	}

	/**
	 * Get current account information for React component
	 */
	get accountInfo() {
		return {
			id: this.currentAccount.id,
			name: this.currentAccount.name,
			subdomain: this.currentAccount.subdomain
		};
	}

	/**
	 * Get current user information for React component
	 */
	get userInfo() {
		return {
			id: this.currentUser.id,
			name: this.currentUser.name,
			email: this.currentUser.email
		};
	}

	/**
	 * Callback for React component lifecycle events.
	 * Used to toggle loading spinner and make the selector visible after mount.
	 */
	@action
	eventLifecycleCallback(message) {
		if (message?.action === LIFECYCLE_EVENTS.componentMounted) {
			this.isComponentLoading = false;
			const mountEl = document.getElementById(
				this.reactWidgetComponentMap.selectorId
			);
			if (mountEl) {
				mountEl.style.display = 'block';
			}
		}
	}

	/**
	 * Called when the user selects a template inside the React component.
	 * Emits the selected template to the parent context if handler is passed.
	 *
	 * @param {Object} template - The selected template object.
	 */
	@action
	onSelectChange(template) {
		if (this.args.onSelectChange) {
			this.args.onSelectChange(template);
		}
	}
}
