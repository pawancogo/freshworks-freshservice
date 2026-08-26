import { inject as service } from '@ember/service';
import ModuleItilCommonEmberTableComponentsRequesterCellComponent from 'freshservice/components/module-itil-common/ember-table-components/requester-cell/component';

import camelize from 'freshservice/utils/snakecase-camelcase';
/**
 * This component is used to display acknowledged by field in table
 * Extends and overrides the ModuleItilCommonEmberTableComponentsRequesterCellComponent.
 * Because agent name need to shown here.
 */
export default class ModuleAMSListTableComponentsAcknowledgedByCellComponent extends ModuleItilCommonEmberTableComponentsRequesterCellComponent {

	@service store;

	get requester() {
		// adding try/catch as in acceptance test causing issues
		try {
			const acknowledgedById = this.args.value;
			let reqData = acknowledgedById ? this.store.peekRecord('agent', acknowledgedById) || this.store.peekRecord('user', acknowledgedById) : {};

			// If agent is not a store object, camelizing the data
			return (this.args.isRawObject ? camelize(reqData) : reqData);
		} catch (e) {
			/* eslint-disable no-console */
			console.log(e);
		}
		return {};
	}
}
