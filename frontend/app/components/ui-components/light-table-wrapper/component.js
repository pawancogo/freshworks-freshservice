/* eslint-disable ember/no-get */
import Component from "@ember/component";
import { isEmpty } from "@ember/utils";
import { get, computed } from "@ember/object";

export default Component.extend({
	multiSelect: false,
	defaultClass: "table-wrap",
	pagelessScroll: false,
	skipFooterPagination: false,

	rowsCount: computed("table", function () {
		return this.table.rows.length;
	}),

	showFooterPagination: computed("meta.totalPages", function () {
		return !this.skipFooterPagination && (this.get("meta.totalPages") > 1);
	}),

	canLoadMore: computed("pagelessScroll", "meta.start_token", function () {
		return !isEmpty(this.meta) && !isEmpty(this.meta.start_token);
	}),

	isAllSelected: computed("table.{rows,selectedRows}", function () {
		return this.table.selectedRows.length == this.table.rows.length;
	}),

	actions: {
		toggleSelectAll() {
			if (!this.isAllSelected) {
				this.get("table.rows").setEach("selected", true);
			} else {
				this.get("table.selectedRows").setEach("selected", false);
			}
		},

		cellClick(column, row) {
			let action = get(this, "cellClick");
			this._invokeIfDefined(action, column, row);
		},

		selectRow(row) {
			let isSelected = row.get("selected");
			row.set("selected", !isSelected);
		},

		onColumnClick(column) {
			let action = get(this, "onColumnClick");
			this._invokeIfDefined(action, column);
		},

		setPageNav(page) {
			let action = get(this, "setPageNav");
			this._invokeIfDefined(action, page);
		},

		applyColumns(columnsVisibilityState) {
			get(this, "setColumns")(columnsVisibilityState);
		},

		resetColumns(columnsVisibilityState) {
			const action = get(this, "resetColumns");
			if (typeof action === 'function') {
				action.call(this, columnsVisibilityState);
			}
		},
	},

	_invokeIfDefined(_action, ...args) {
		if (typeof _action === "function") {
			_action.apply(null, args);
		}
	},
});
