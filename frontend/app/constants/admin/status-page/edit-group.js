const editGroupForm = {
  name: 'status-page-edit-group',
  formOptions: { class: 'ember-form'},
  fields: [
      {
        name: 'renderServiceComponents',
        inputType: 'render-component',
        fieldOptions: {
          componentPath: 'admin/status-page/manage/edit/render-components'
        },
        fields: [
          {
            name: 'name',
            label: 'fs.status_page.edit_group.group_name',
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
  editGroupForm
};
