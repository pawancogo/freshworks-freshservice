import DynamicForm from 'ember-dynamic-form/components/dynamic-form-for/component';

export default DynamicForm.extend({
	init() {
		const gridColCount = 2;

		/* The form is treated as a two column grid and this function determines the classes for each form field so that it can be positioned within the grid based on the grid's column count and the field's position.
		'col-1', 'col-2': these classes are used to place the field in grid column 1 or 2.
		'single-field': this is for fields which span across both columns like dependent fields, dynamic sections, paragraph, content, attachments etc.
		*/
		function addClasses(fields, applyColumnClasses) {
			fields && fields.forEach(field => {

				if (applyColumnClasses) {
					if (field.fieldOptions?.col_span == 2) {
						field.fieldClasses += ' single-field';
					} else {
						const colNo = ((field.fieldOptions?.position - 1) % gridColCount) + 1;
						field.fieldClasses += ` col-${colNo}`;
					}
				}

				if (field.fields?.length && (field.inputType != 'power-select-dependent-field' || field.fieldOptions.isSection)) {
					addClasses(field.fields, !field.fieldOptions.isSection);
				}

			});
		}
		addClasses(this.schema.fields, true);

		this._super();
	}
});
