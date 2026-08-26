const editSubgroupForm = {
  name: 'status-page-edit-subgroup',
  formOptions: { class: 'ember-form'},
  fields: [
      {
        name: 'group',
        inputType: 'power-select-field',
        label: 'fs.status_page.edit_subgroup.grouped_under',
        editable: true,
        optionLabelPath: 'name',
        fieldOptions: {
          selectedItemComponent: 'ui-components/dropdown/select-option/with-parent-label',
        },
        renderInPlace: true,
        fieldClasses: 'edit-service-components-dropdown'
      },
      {
        name: 'addService',
        inputType: 'render-component',
        disableCamelize: true,
        fieldOptions: {
          componentPath: 'admin/status-page/manage/edit/services-in-group'
        },
        fields: [
          {
            name: 'name',
            label: 'fs.status_page.edit_subgroup.subgroup_name',
            inputType   : 'text-field',
            editable    : true,
            required    : true,
            autocomplete: "off"
          }
        ]
      },
      {
				name: 'displayOptions',
        inputType: 'static-rich-text-field',
        visible: true,
				label: 'fs.status_page.edit_service_component.display_options',
				fieldClasses: 'mt24',
      },
      {
				name: 'uptimeHistory',
        inputType: 'render-component',
				label: 'fs.status_page.edit_subgroup.uptime_history.title',
        fieldOptions: {
          componentPath: 'ui-components/switch-with-description',
					description: 'fs.status_page.edit_subgroup.uptime_history.description',
					type: 'no-card'
        },
        fields: []
      },
      {
				name: 'expandOnLoad',
        inputType: 'render-component',
				label: 'fs.status_page.edit_subgroup.expand_on_load.title',
        fieldOptions: {
          componentPath: 'ui-components/switch-with-description',
					description: 'fs.status_page.edit_subgroup.expand_on_load.description',
					type: 'no-card'
        },
        fields: []
      },
  ]
};

export {
  editSubgroupForm
};
