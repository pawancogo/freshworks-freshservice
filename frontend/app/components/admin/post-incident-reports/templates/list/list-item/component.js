import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';

/**
 * ListItemComponent is responsible for displaying details of a list item,
 * including fetching and displaying the agent who created the item.
 *
 * @class ListItemComponent
 * @extends Component
 * @param {Object} intl - Service for internationalization.
 * @param {Object} agentsGroups - Service to fetch agents groups.
 */

const DEFAULT_TEMPLATE = 'Freshservice PIR template';
export default class ListItemComponent extends Component {
	@service intl;
	@service agentsGroups;

	@reads('args.listItem') pirTemplate;

	/**
	 * Returns a filtered list of actions based on the conditions specified in each action.
	 * Each action includes a condition function, a test ID, an action callback, and a label.
	 * The actions are filtered to include only those that meet their respective conditions
	 * for the given pirTemplate.
	 *
	 * @returns {Array} Filtered list of actions
	 */
	get actionsList() {
		const actions = [
			{
				condition: (pirTemplate) => !pirTemplate.primary && pirTemplate.state,
				testId: 'mark-as-primary-action',
				action: this.args.onMarkAsPrimary,
				labelKey: 'fs.common.mark_as_primary',
			},
			{
				testId: 'clone-action',
				labelKey: 'fs.common.clone',
				type: 'link',
			},
			{
				testId: 'export-action',
				action: this.args.onExport,
				labelKey: 'fs.common.export',
			},
			{
				condition: (pirTemplate) =>
					!(pirTemplate.primary || this.isDefaultTemplate),
				testId: 'delete-action',
				action: this.args.onDelete,
				labelKey: 'fs.common.delete',
			},
		];

		return actions.filter(
			(action) => !action.condition || action.condition(this.pirTemplate)
		);
	}

	/**
	 * TODO: This is a temporary addition and will be removed once Freddy's changes are complete.
	 */
	get isDefaultTemplate() {
		return this.pirTemplate.title === DEFAULT_TEMPLATE;
	}

	get createdBy() {
		const agent = this.agentsGroups.getAgent(
			this.pirTemplate.createdBy.get('id')
		);
		return agent ? agent : { name: this.intl.t('fs.common.forgotten_user') };
	}

	/**
	 * Provides route names for different template actions (edit, clone, etc.)
	 * based on the base route.
	 * @returns {Object} An object containing route names for various template actions.
	 */
	get templateRoutes() {
		const templateBaseRoute = "admin.post-incident-reports.templates";
		return {
			edit: `${templateBaseRoute}.edit`,
			clone: `${templateBaseRoute}.clone`,
		};
	}

	/**
	 * Action to handle the click event on a list item.
	 * Closes the dropdown and executes the provided action with the given PIR template.
	 *
	 * @param {Object} dropdown - The dropdown object containing actions.
	 * @param {Function} action - The action to be executed.
	 * @param {Object} args - Additional arguments to be passed to the action.
	 */
	@action
	handleListItemClick(dropdown, action, ...args) {
		dropdown?.actions.close();
		action(...args);
	}
}
