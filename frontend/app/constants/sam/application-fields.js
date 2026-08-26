import ENV from 'freshservice/config/environment';

const SOFTWARE_STATUSES = [
  {
    name: "restricted",
    value: 'fs.applications.list.status_map.restricted'
  },
  {
    name: "ignored",
    value: 'fs.applications.list.status_map.ignored'
  },
  {
    name: "managed",
    value: 'fs.applications.list.status_map.managed'
  },
  {
    name: "discovered",
    value: 'fs.applications.list.status_map.discovered'
  },
  {
    name: "disabled",
    value: 'fs.applications.list.status_map.disabled'
  },
  {
    name: "in review",
    value: 'fs.applications.list.status_map.in_review'
  }
];

const SOFTWARE_TYPES_ARRAY = [
  {
    name: "saas",
    value: 'fs.common.saas'
  },
  {
    name: "desktop",
    value: 'fs.common.desktop'
  },
  {
    name: "mobile",
    value: 'fs.common.mobile'
  },
];

const NEW_SOFTWARE_FORM_FIELDS = {
  name: {
    inputType: 'auto-complete',
    link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/api/_/softwares` : `/api/_/softwares`,
    optionValuePath: 'name',
    optionLabelPath: 'name',
    optionTargetPath: 'software',
    renderInPlace: true,
    fieldOptions: {
      searchEnabled: true,
      optionsComponent: 'module-sam/form/select-options',
      selectedItemComponent: 'module-sam/form/selected-option',
      allowClear: true,
      creatable: true,
      minSearchCharLength: '2'
    }
  },
  application_type: {
    getChoices: SOFTWARE_TYPES_ARRAY,
    optionLabelPath: 'value',
    optionValuePath: 'name',
    renderInPlace: true
  },
  status: {
    getChoices: SOFTWARE_STATUSES,
    optionLabelPath: 'value',
    optionValuePath: 'name',
    renderInPlace: true
  },
  manufacturer_id: {
    inputType: 'auto-complete',
    link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/api/_/vendors/search` : `/api/_/vendors/search`,
    optionTargetPath: 'vendors',
    optionLabelPath: 'name',
    optionValuePath: '',
    name: 'manufacturer',
    renderInPlace: true,
    fieldOptions: {
      allowClear: true,
    }
  },
  category_id: {
    inputType: 'auto-complete',
    link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/api/_/application_categories/suggest` : `/api/_/application_categories/suggest`,
    optionTargetPath: 'application_categories',
    optionLabelPath: 'name',
    optionValuePath: 'name',
    name: 'category',
    renderInPlace: true,
    fieldOptions: {
      allowClear: true,
      creatable: true
    }
  },
  user_id: {
    inputType: 'auto-complete',
    link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/api/_/search/autocomplete/requesters` : `/api/_/search/autocomplete/requesters`,
    optionTargetPath: 'results',
    optionLabelPath: 'value',
    optionValuePath: '',
    name: 'managedBy',
    renderInPlace: true,
    fieldOptions: {
      allowClear: true,
      optionsComponent: 'form-fields/user-field/select-options'
    }
  },
  date: {
    fieldOptions: {
      allowClear: true
    }
  },
  dropdown_blank: {
    optionValuePath: '_id',
    renderInPlace: true,
    fieldOptions: {
      allowClear: true
    }
  },
  workspace_id: {
    renderInPlace: true,
    fieldOptions: {
      optionsComponent: 'ui-components/dropdown/workspace/select-option',
      selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
    }
  }
};

export {
  NEW_SOFTWARE_FORM_FIELDS
}