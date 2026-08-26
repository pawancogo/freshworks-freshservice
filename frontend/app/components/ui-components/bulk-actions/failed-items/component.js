import Component from "@glimmer/component";
import * as commonUtils from 'freshservice/utils/common';

import { action } from "@ember/object";
import { pluralize } from "ember-inflector";
import { inject as service } from "@ember/service";
import { ENTITY_TYPE } from "freshservice/constants/workload";

/*
 class UiComponentsBulkActionsFailedItems

 Usage of this component to show bulk actions failure in side modal

_template.hbs_
  ```handlebars
  	<UiComponents::BulkActions::FailedItems
    	@module 						 = {{this.module}}
    	@bulkFailedItemsInfo = {{this.bulkFailedItemsInfo}}
    	@bulkSelectedItems	 = {{this.bulkSelectedItems}} />
	```

  ### Params
  @module : String - Name of the itil module (ex: `ticket`)
  @bulkFailedItemsInfo : Object - Failure response object
	{
		"invalid_mandatory_fields_tkts": [],
		"invalid_closure_rules_tkts": [],
		"invalid_business_rules_tkts": [],
		"unprivileged_tickets": []
  }
  @bulkSelectedItems : Array of failed item objects (ex: ticket, problem, etc.,)
*/
export default class UiComponentsBulkActionsFailedItems extends Component {
	@service intl;
	@service store;

	pluralModule = pluralize(this.args.module);
	selectedItems = this.args.bulkSelectedItems;
	bulkFailedItemsHash = this.args.bulkFailedItemsInfo;
	customFailedItemsHash = {};

	get isPCRModule() {
		return [ENTITY_TYPE.CHANGE, ENTITY_TYPE.RELEASE, ENTITY_TYPE.PROBLEM].includes(this.args.module);
	}

	get moduleConfig() {
		return this.args.config;
	}

	constructor() {
		super(...arguments);
		this.constructFailedItems();
	}

	constructFailedItems() {
		let errorHeading;

		this.bulkFailedItemsHash.forEach(item => {
			errorHeading = item.errorHeading || this.intl.t(`fs.bulk_actions.error_heading.${item.code}`, { module: this.moduleConfig?.modulePlural });
			let entityIds = this.selectedItems.filter((entity) => entity.displayId ? item.ids.includes(+entity.displayId): item.ids.includes(+entity.id));
			this.customFailedItemsHash[errorHeading] = entityIds;
		})
	}

	@action
	fetchIssueStatus(item) {
		return this.store.peekRecord('projectTaskStatus', item.statusId).label;
	}

	@action
	openDetailsPage(item) {
		let path = this.isPCRModule ? 'itil' : 'helpdesk';
		if (this.args.module === ENTITY_TYPE.PROJECT_TASK) {
			let project = this.store.peekRecord('project', item.projectId);
			commonUtils.openUrl(`/a/project_management/ws/${project.key}/tasks/${item.key}`, 0, true);
		}
		else {
			commonUtils.openUrl(`${path}/${this.pluralModule}/${item.displayId}`, 0, true);
		}
		// TODO: this.router.transitionTo();
	}
}
