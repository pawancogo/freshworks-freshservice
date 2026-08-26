import Component from '@ember/component';
import {get, computed} from '@ember/object';

export default Component.extend({
	tagName: '',
	customNavText: false,

	startRecord: computed('page', 'totalRecords', function () {
		let perPageRecords = get(this, 'perPageRecords');
		let totalRecords = get(this, 'totalRecords');
		let page = get(this, 'page');

		let cond = ((page - 1) * perPageRecords + 1) > totalRecords;
		return cond ? totalRecords : (page - 1) * perPageRecords + 1;
	}),

	endRecord: computed('page', 'totalRecords', function () {
		let startRecord = get(this, 'startRecord');
		let perPageRecords = get(this, 'perPageRecords');
		let totalRecords = get(this, 'totalRecords');

		let cond = (startRecord + perPageRecords - 1) > totalRecords;
		return cond ? totalRecords : (startRecord + perPageRecords - 1);
	}),
});
