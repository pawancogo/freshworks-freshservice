import Copyable from 'ember-data-copyable'; 

import { attr } from '@ember-data/model';
import { fragmentArray } from 'ember-data-model-fragments/attributes';
import { memberAction } from 'ember-api-actions';
import { A } from '@ember/array';

import ModuleViewModel from 'freshservice/models/module-view';

export default class KanbanBoardModel extends ModuleViewModel.extend(Copyable) {
	@attr('number', { defaultValue() { return 1 } }) moduleType; // TPCR - for phase 1 its only ticket
	@attr('boolean') editable; //Default Board, will be non editable
	@attr('number', { defaultValue() { return 1 } }) columnType; // for phase 1 its just 'status'
	@attr([]) columnOrder;
	@attr([]) columnMappings;
	@fragmentArray('fragments/board/wip-limit', {
		defaultValue() {
			return A([])
		}
	}) wipLimit;
	@attr('boolean', { defaultValue() { return false } }) customSort;

	@attr('number') workspaceId;

	updateColumnProperties = memberAction({
		path: 'configure-column',
		type: 'POST'
	});

	//Used for saveAs board -  // In next phase we will remove 'model','columnType', 'orderBy', 'orderType'
	copyableOptions = {
		ignoreAttributes: [
			'columnType',
			'columnMappings',
			'editable',
			'moduleType',
			'orderBy',
			'orderType',
			'userId',
			'default'
		]
	}
}
