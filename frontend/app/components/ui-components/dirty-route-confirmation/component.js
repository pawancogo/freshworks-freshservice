import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

/**
 * Component to handle dirty route confirmation.
 * This component is responsible for managing the state of the form,
 * handling route transitions, and showing a confirmation dialog if there are unsaved changes.
 */
export default class DirtyRouteConfirmationComponent extends Component {
	@reads('args.model') model;
	@reads('args.abortTransitionRoute') abortTransitionRoute;

	@service router;
	@service intl;

	@tracked showConfirmation = false;

	transitionRoute = null;
	transitionArgs = {};

	constructor() {
		super(...arguments);
		this.router.on('routeWillChange', this, this.handleTransition);
		if (this.args.enableNativeUnloadPrompt) {
			window.addEventListener('beforeunload', this.beforeUnloadListener);
		}
	}
	
	get labels() {
		return {
			title: this.args.title || this.intl.t('fs.common.discard_the_changes'),
			cancelText: this.args.cancelText || this.intl.t('fs.common.no'),
			confirmText: this.args.confirmText || this.intl.t('fs.common.confirm_discard')
		}
	}
	
	get isDirty() {
		return this.args.isFormDirty
			? this.args.isFormDirty()
			: this.model.hasDirtyAttributes;
	}

	/**
	 * Handles the route transition.
	 * Shows the cancel dialog if the form is dirty and the transition is to a new route.
	 * Aborts the transition and stores the target route name.
	 *
	 * @param {Object} transition - The current transition object.
	 */
	handleTransition(transition) {
		const isFormDirty = this.args.isFormDirty
			? this.args.isFormDirty()
			: this.model.hasDirtyAttributes;
		if (!this.transitionRoute && isFormDirty) {
			this.showConfirmation = true;
			this.transitionRoute = transition.to.name;
			this.transitionArgs = transition.to.params;
			transition.abort();
		}
	}
	
	@action
	beforeUnloadListener(event) {
		if (this.isDirty) {
			event.preventDefault();
			event.returnValue = '';
			return '';
		}
		return undefined;
	}

	/**
	 * Action to cancel changes and handle route transition.
	 * Rolls back the model attributes, closes the dialog.
	 * and transitions to the specified route.
	 */
	@action
	cancelChanges() {
		this.model.rollbackAttributes();
		this.showConfirmation = false;
		if (!this.transitionRoute) {
			this.transitionRoute = this.abortTransitionRoute;
		}
		this.router.transitionTo(this.transitionRoute, { queryParams: this.transitionArgs });
	}

	/**
	 * Action to cancel the transition.
	 * Calls the onUpdateTransitionRoute action with null to reset the transition route.
	 */
	@action
	cancelTransition() {
		this.transitionRoute = null;
		this.transitionArgs = {};
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.router.off('routeWillChange', this, this.handleTransition);
		if (this.args.enableNativeUnloadPrompt) {
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
		}
	}
}
