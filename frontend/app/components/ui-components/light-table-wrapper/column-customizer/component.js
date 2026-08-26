/* eslint-disable ember/no-get */
import Component from '@ember/component';
import { get, set, observer, computed } from '@ember/object';
import { inject as service } from '@ember/service';

export default Component.extend({
  testId: 'column-customizer',
	classNameBindings: ['testId'],
	attributeBindings: ['testId:data-test-id'],
	intl: service(),

	applyLabel: computed('setColumnsLabel', function() {
    return this.setColumnsLabel || this.intl.t("fs.common.apply");
  }),

  cancelLabel: computed('resetColumnsLabel', function() {
    return this.resetColumnsLabel || this.intl.t("fs.common.cancel");
  }),

  isModernMode: computed(function() {
	return window.mode === 'modern-ui';
  }),

	syncHiddenState() {
		// update incoming 'hidden' state for the sorted columns, skipping first col (checkbox)
		get(this, "columns").forEach((column) => {
			if (column.hidden) {
				set(column, "_hidden", column.hidden);
			}
		});
	},

	init() {
		this._super(...arguments);
		this.syncHiddenState();
	},

	// eslint-disable-next-line ember/no-observers
	columnsObserver: observer('columns.[]', function () {
		this.syncHiddenState();
  }),

	didRender() {
		this._super(...arguments);

		let listSortFn = (columnA, columnB) => (+columnA["hidden"] - +columnB["hidden"]); // visible columns on the top
		let sortedCols = get(this, "columns").sort(listSortFn); // columns in the table will also get re-ordered !!!

		set(this, "columns", sortedCols);
	},

	actions: {
		toggleProperty(column, prop) {
			const fixedColumns = get(this, "fixedColumns") || [];
			if (fixedColumns.includes(column.valuePath) ||  !column.canDisable) {
				return;
			}
			let prp = get(column, prop);
			let _prp = get(column, `_${prop}`);
			let val = (_prp === undefined) ? prp : _prp;

			set(column, `_${prop}`, !val); // save current 'checked' state in temp '_hidden' attr
		},

		applyColumns(dropdown) {
			get(this, "columns").forEach(c => set(c, "hidden", !!get(c, "_hidden"))); // temp state --> actual attr

			const columnsVisibilityState = get(this, "columns").reduce((acc, column) => {
				acc[column.valuePath] = column.hidden;
				return acc;
			}, {});
			get(this, "applyColumns")(columnsVisibilityState); // commit

			dropdown.actions.close();
		},

		resetColumns(dropdown) {
			// Reset all columns to their default visibility
			// get(this, "columns").forEach(c => set(c, "hidden", !!get(c, "_hidden"))); // temp state --> actual attr

			const columnsVisibilityState = get(this, "columns").reduce((acc, column) => {
				acc[column.valuePath] = !!get(column, "_hidden");
				return acc;
			}, {});
			get(this, "resetColumns")(columnsVisibilityState);
			dropdown.actions.close();
		}
	}
})
