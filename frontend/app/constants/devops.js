import {
    GLOBAL_WORKSPACE_DISPLAY_ID,
    PRIMARY_WORKSPACE_DISPLAY_ID
} from 'freshservice/constants/workspace/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import {
    validator
} from 'ember-cp-validations';
import { capitalize } from '@ember/string';

const DEVOPS_APPS_LIST_INFO = {
    //videoUrl needs to be changed, sundar has to give new video content
    videoUrl: 'https://fast.wistia.net/embed/iframe/xcht66cwcc?rel=0&autoplay=1', //TODO: need to change once sundar given proper video
    imgIcon: 'play',
    emptySection: '/a/assets/images/devops-tools/integrate-devops.svg',
    integrateHelpPage: 'https://support.freshservice.com/en/support/solutions/folders/50000001784'
};

const HELP_VIDEOS = {
    connection: [{
        title: 'fs.devops.sidebar.connection_guide',
        videoUrl: 'https://fast.wistia.com/embed/iframe/3accy2efb4?rel=0&autoplay=1',
    },
    {
        title: 'fs.devops.detail.how_to_setup',
        videoUrl: 'https://fast.wistia.com/embed/iframe/hmh5iitw8f?rel=0&autoplay=1',
    }],
    recipe: [{
        title: 'fs.devops.detail.triggers',
        videoUrl: 'https://fast.wistia.com/embed/iframe/fm6v2dl8sy?rel=0&autoplay=1',
    },
    {
        title: 'fs.devops.detail.actions',
        videoUrl: 'https://fast.wistia.com/embed/iframe/hizfawzh9e?rel=0&autoplay=1',
    }]
}

const CONNECTIONS_INFO = {
    imgUrl: '/a/assets/images/empty-states/no-search-result.svg',
    emptyMsg: 'fs.devops.detail.no_connections', 
    hintMsg: 'fs.devops.detail.no_connection_hint',
    createEntity: 'fs.devops.create_connection',
    watchSetupVideo: 'fs.devops.detail.watch_setup',
    videoUrl: 'https://fast.wistia.com/embed/iframe/hmh5iitw8f?rel=0&autoplay=1',
}

const RECIPES_INFO = {
    imgUrl: '/a/assets/images/empty-states/no-search-result.svg',
    emptyMsg: 'fs.devops.detail.no_recipe', 
    hintMsg: 'fs.devops.detail.no_recipe_hint',
    createEntity: 'fs.devops.create_recipe',
    importEntity: 'fs.devops.import_recipe',
    watchSetupVideo: 'fs.devops.sidebar.recipe_guide',
    videoUrl: 'https://fast.wistia.com/embed/iframe/a6l3cpf8gx?rel=0&autoplay=1',
}

const DEVOPS_APPS = {
    GITHUB: 'github_connector',
    AZURE: 'azure_devops_connector',
    JIRA: 'jira_connector_1'
}

const DEVOPS_TOOLS = {
    OVERVIEW: 'overview',
    CONNECTION: 'connection',
    RECIPE: 'recipe'
}

const IMPORT_EXPORT_SUPPORT_LINK = 'https://support.freshservice.com/en/support/solutions/articles/50000010431-how-to-import-recipes-of-azure-devops-integrations-from-sandbox-to-production-environment-';

const MKP_DEVOPS_MAPPING = {
    //Github
    'github_connector': {
            devops_app_id: 1,
            credential_type: 5
    },
    //Azure
    'azure_devops_connector': {
        devops_app_id: 2,
        credential_type: 5
    },
    //Jira
    'jira_connector_1': {
            devops_app_id: 3,
            credential_type: 2
    }
}

const APP_ADDITIONAL_FORM_FIELDS = {
    JIRA: [{
        name: 'hostName',
        label: 'fs.devops.form.host_name',
        placeholder: 'fs.devops.form.host_name',
        inputType: 'text-field',
        editable: true,
        required: true,
        autocomplete: 'off',
				hint: 'fs.devops.host_name_helpertext',
				fieldClasses: 'hostname-field'
    }],
    AZRUE: [{
        name: 'orgName',
        label: 'fs.devops.form.org_name',
        placeholder: 'fs.devops.form.org_name',
        inputType: 'text-field',
        editable: true,
        required: true,
        autocomplete: 'off'
    }]
};

const createConnectionTabs = (currentAccount, intl, applicationName, isEditAction) => {
    return [
		{
			name: 'select-credential',
			index: 0,
			title: isEditAction ? intl.t('fs.devops.form.credential') : intl.t('fs.devops.select_credential'),
			componentName: 'admin/devops-tools/create-connection/select-credential',
			formSchema: fetchFormFields(currentAccount, intl, applicationName, 'connections', 'select')
		},
		{
			name: 'create-connection',
			index: 1,
			title: isEditAction ? intl.t('fs.devops.connection') : intl.t('fs.devops.create_connection'),
			componentName: 'admin/devops-tools/form',
			formSchema: fetchFormFields(currentAccount, intl, applicationName, 'connections', 'create'),
			confirmButtonText: isEditAction ? intl.t('fs.form.button.save') : intl.t('fs.devops.create_connection'),
			saveId: 'connection-recipe-form-modal-footer'
		}
	];
}

const addCredentialRadioOptions = (intl) => {
    return [{ 'id': 'new-credential', 'value': true, label: capitalize(intl.t('fs.devops.new_credential').toLowerCase()) }, { 'id': 'existing-credential', 'value': false, label: intl.t('fs.devops.existing_credential') }]
} 

const textValidator = {
    validators: [
            validator('presence', { presence: true, ignoreBlank: true }),
            validator('length', {
                    min: 1,
                    max: 255
            })
    ]
}

const FORM_VALIDATIONS = {
    'CONNECTION' : {
            connectionName: textValidator,
            credentialsStoreId: validator('presence', true)
    },
    'EXISTING_CREDENTIAL': {
            credentialsStoreId: validator('presence', true)
    },
    'RECIPE': {
            name: textValidator
    },
    'CREDENTIAL': {
            name: textValidator,
            credentialType: validator('presence', true),
            appName: validator('presence', true)
    }
}

const formValidationSchema = (selectedItem, appName) => {
    let defaultValidations;
    if(selectedItem === 'recipes') {
            defaultValidations =  FORM_VALIDATIONS.RECIPE;
    } else if(selectedItem === 'connections') {
            defaultValidations =  FORM_VALIDATIONS.CONNECTION;
            if (appName === DEVOPS_APPS.AZURE) {
                    defaultValidations['orgName'] = textValidator;
            } else if (appName === DEVOPS_APPS.JIRA) {
                    defaultValidations['hostName'] = textValidator;
            }
    } else{
            defaultValidations = FORM_VALIDATIONS.CREDENTIAL;
            if (appName === DEVOPS_APPS.JIRA) {
                    defaultValidations['username'] = textValidator;
                    defaultValidations['password'] = textValidator;
            } else {
                    defaultValidations['personalAccessToken'] = textValidator;
            }
    }
    return {...defaultValidations}
}

const existingCredentialFormValidationSchema = () => {
    return { ...FORM_VALIDATIONS.EXISTING_CREDENTIAL }
}

const fetchFormFields = (currentAccount, intl, applicationName, selectedItem, step) => {
    let workspaceId = currentAccount.isSingleWsMode ? PRIMARY_WORKSPACE_DISPLAY_ID : GLOBAL_WORKSPACE_DISPLAY_ID;
    let CONNECTIONS = [];
    if (step === 'create') {
        CONNECTIONS.push({
            name: 'connection_name',
            label: intl.t('fs.devops.form.connection_field'),
            placeholder: intl.t('fs.devops.form.connection_placeholder'),
            inputType: 'text-field',
            editable: true,
            required: true,
            autocomplete: 'off'
        });
    }
    if (step === 'select') {
        CONNECTIONS.push({
            name: 'credentialsStoreId',
            label: intl.t('fs.devops.form.choose_credential'),
            placeholder: intl.t('fs.common.choose'),
            optionLabelPath: 'name',
            optionTargetPath : 'credentials',
            inputType: 'auto-complete',
            link: `/api/_/ws/${workspaceId}/credentials/list?credential_type=${MKP_DEVOPS_MAPPING[applicationName].credential_type}&app_name=${applicationName}`,
            editable: true,
            required: true,
            renderInPlace: true,
            searchEnabled: true,
            fieldOptions: {
                ignoreSearchUrlPath: true,
                searchUrlParam: 'search_key',
                hasDefaultChoices: true
            },
            fieldClasses: 'credential-field'
        })
    }
    let RECIPES =  [
            {
                    name: 'recipe_template_id',
                    label: intl.t('fs.templates.select_template_label'),
                    placeholder: intl.t('fs.templates.select_template_label'),
                    inputType: 'power-select-field',
                    optionLabelPath: 'title',
                    optionValuePath: 'id',
                    editable: true,
                    required: false,
                    renderInPlace: true,
                    autocomplete: 'off',
                    getChoices: []
            },
            {
                    name: 'name',
                    inputType: 'text-field',
                    label: intl.t('fs.common.name'),
                    autocomplete: 'off',
                    editable: true,
                    maxlength: 255,
                    required: true,
                    renderInPlace: true
            },
            {
                    name: 'description',
                    inputType: 'textarea-field',
                    label: intl.t('fs.common.description'),
                    autocomplete: 'off',
                    editable: true,
                    maxlength: 1024,
                    required: true,
                    renderInPlace: true,
                    hidden: true
            }
    ]


    /**
     * Need to load addditional Fields based on App
     * Github: No extra fields
     * Azure: 1 extra field -> orgname
     * JIRA: 1 extra field -> hostname
     */
    if (applicationName !== DEVOPS_APPS.GITHUB && step === 'create') {
            let additionalFields = translatePaths(APP_ADDITIONAL_FORM_FIELDS[applicationName === DEVOPS_APPS.AZURE ? 'AZRUE' : 'JIRA'], intl);
            CONNECTIONS.push(...additionalFields);
    }

    return {
            name: 'devops-form-schema',
            formOptions: {
                    class: 'ember-form'
            },
            fields: selectedItem === 'connections' ? CONNECTIONS : RECIPES
    };
}

const fetchCredentialFormfields = (applicationName, intl) => {
    let credentialFormfields = [
        {
            name: 'name',
            inputType: 'text-field',
            label: intl.t('fs.devops.credentials.name'),
            autocomplete: 'off',
            editable: true,
            maxlength: 255,
            required: true,
            renderInPlace: true
        },
        {
            name: 'appName',
            label: intl.t('fs.devops.credentials.app_name'),
            placeholder: intl.t('fs.devops.credentials.app_name'),
            inputType: 'power-select-field',
            optionLabelPath: 'displayName',
            optionValuePath: 'name',
            editable: false,
            required: true,
            renderInPlace: true,
            autocomplete: 'off',
            getChoices: []
        },
        {
            name: 'credentialType',
            label: intl.t('fs.common.type'),
            placeholder: intl.t('fs.common.type'),
            inputType: 'power-select-field',
            optionLabelPath: 'value',
            optionValuePath: 'id',
            editable: false,
            required: true,
            renderInPlace: true,
            autocomplete: 'off',
            getChoices: [{
                id: 5,
                value: intl.t('fs.devops.credentials.access_token')
            },
            {
                id: 2,
                value: intl.t('fs.devops.credentials.basic_auth')
            }]
        }
    ]
    if(applicationName === DEVOPS_APPS.GITHUB || applicationName === DEVOPS_APPS.AZURE) {
        credentialFormfields.push({
            name: 'personalAccessToken',
            inputType: 'text-field',
            label: intl.t('fs.devops.credentials.access_token'),
            autocomplete: 'off',
            disableCamelize: true,
            editable: true,
            maxlength: 255,
            required: true,
            renderInPlace: true
        })
    } else if(applicationName === DEVOPS_APPS.JIRA){
            credentialFormfields.push({
                    name: 'username',
                    inputType: 'text-field',
                    label: intl.t('fs.integrations.time_entry_apps.harvest.username'),
                    autocomplete: 'off',
                    disableCamelize: true,
                    editable: true,
                    maxlength: 255,
                    required: true,
                    renderInPlace: true
            },
            {
                    name: 'password',
                    inputType: 'text-field',
                    label: intl.t('fs.devops.credentials.api_token'),
                    autocomplete: 'off',
                    disableCamelize: true,
                    editable: true,
                    maxlength: 255,
                    required: true,
                    renderInPlace: true
            })
    }
    return {
            name: 'credential-form-schema',
            formOptions: {
                    class: 'ember-form'
            },
            fields: credentialFormfields
    };
}

const APP_IDS = {
  JIRA: 3,
  AZURE: 2,
  GITHUB: 1
}

const ENTITY_TYPES = [
	{
			model: 'work-item',
			title: "fs.devops.work_items",
			viewCard: "module-changes/details/tabs/devops/work-item-card",
			associationCard: "module-changes/details/tabs/devops/associate-items/work-item-card",
			apiVal: 'workitem',
			apps: [APP_IDS.AZURE, APP_IDS.JIRA],
			associateMaxLimit: 500,
			isQuerySearchSupported: true
	},
	{
			model: 'pull-request',
			title: "fs.devops.pull_requests",
			viewCard: "module-changes/details/tabs/devops/pull-request-card",
			associationCard: "module-changes/details/tabs/devops/associate-items/pull-request-card",
			apiVal: 'pull_request',
			apps: [APP_IDS.GITHUB, APP_IDS.AZURE],
			associateMaxLimit: 500,
			isQuerySearchSupported: false
	},
  {
   model: 'pipeline-run',
   title: "fs.devops.pipeline_runs",
   viewCard: "module-changes/details/tabs/devops/pipeline-card",
  }
];

const FILTER_FIELDS = {
  azure_devops: {
      "work-item": [
          {
              value: "[System.Title]",
              text: "fs.common.title",
              fieldType: "default_title",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.contains",
                      value: "contains",
                  },
              ],
          },
          {
              value: "[System.AssignedTo]",
              text: "fs.tickets.oncall_details.assignee",
              fieldType: "default_assigned",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.contains",
                      value: "contains",
                  },
              ],
          },
          {
              value: "[System.WorkItemType]",
              text: "fs.devops.association.filter_fields.work_item_type",
              fieldType: "default_workitem_type",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "[System.State]",
              text: "fs.devops.association.filter_fields.work_item_state",
              fieldType: "default_workitem_state",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "[System.CreatedDate]",
              text: "fs.devops.association.filter_fields.created_date",
              fieldType: "default_created_date",
              domType: "date",
              options: [],
              operators: [
                  {
                      text: "fs.common.between",
                      value: "between",
                  },
              ],
          },
          {
              value: "[System.Tags]",
              text: "fs.common.tags",
              fieldType: "default_tag",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.contains",
                      value: "contains",
                  },
              ],
          },
      ],
      "pull-request": [
          {
              value: "searchCriteria.sourceRefName",
              text: "fs.devops.association.filter_fields.source_branch",
              fieldType: "default_src_branch",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "searchCriteria.targetRefName",
              text: "fs.devops.association.filter_fields.target_branch",
              fieldType: "default_target_branch",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "searchCriteria.queryTimeRangeType",
              text: "fs.applications.detail.created_at",
              fieldType: "default_created_at",
              domType: "date",
              options: [],
              operators: [
                  {
                      text: "fs.common.between",
                      value: "between",
                  },
              ],
          },
      ],
  },
  github: {
      "pull-request": [
          {
              value: "in:title",
              text: "fs.common.title",
              fieldType: "default_title",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.includes",
                      value: "includes",
                  },
              ],
          },
          {
              value: "user",
              text: "fs.devops.association.filter_fields.created_user",
              fieldType: "default_created_user",
              // "domType": "dropdown_blank",
              domType: "text",
              // "options": [],
              // "optionsUrl": "api/_/devops/search_users",
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "assignee",
              text: "fs.tickets.oncall_details.assignee",
              fieldType: "default_assignee",
              // "domType": "dropdown_blank",
              domType: "text",
              // "options": [],
              // "optionsUrl": "api/_/devops/search_users",
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "base",
              text: "fs.devops.association.filter_fields.target_branch",
              fieldType: "default_target_branch",
              domType: "text",
              operators: [
                  {
                      text: "fs.ams.rules.form.includes",
                      value: "includes",
                  },
              ],
          },
          {
              value: "head",
              text: "fs.devops.association.filter_fields.source_branch",
              fieldType: "default_source_branch",
              domType: "text",
              operators: [
                  {
                      text: "fs.ams.rules.form.includes",
                      value: "includes",
                  },
              ],
          },
          {
              value: "created",
              text: "fs.applications.detail.created_at",
              fieldType: "default_created_at",
              domType: "date",
              operators: [
                  {
                      text: "fs.common.between",
                      value: "between",
                  },
              ],
          },
      ],
  },
  jira: {
      "work-item": [
          {
              value: "assignee",
              text: "fs.tickets.oncall_details.assignee",
              fieldType: "default_assignee",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "creator",
              text: "fs.common.created_by",
              fieldType: "default_created_user",
              domType: "text",
              options: [],
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "due",
              text: "fs.common.due_by_date",
              fieldType: "default_due_date",
              domType: "date",
              operators: [
                  {
                      text: "fs.common.between",
                      value: "between",
                  },
              ],
          },
          {
              value: "issueKey",
              text: "fs.devops.association.filter_fields.issue_key",
              fieldType: "default_issue_key",
              domType: "text",
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "type",
              text: "fs.integrations.jira.issue_type",
              fieldType: "default_issue_type",
              domType: "text",
              operators: [
                  {
                      text: "fs.ams.rules.form.is",
                      value: "is",
                  },
              ],
          },
          {
              value: "created",
              text: "fs.common.created_date",
              fieldType: "default_created_at",
              domType: "date",
              operators: [
                  {
                      text: "fs.common.between",
                      value: "between",
                  },
              ],
          },
          {
              value: "updated",
              text: "fs.devops.association.filter_fields.updated_date",
              fieldType: "default_updated_at",
              domType: "date",
              operators: [
                  {
                      text: "fs.common.between",
                      value: "between",
                  },
              ],
          },
      ],
  },
};


const APP_MAP = {
  1 : {
    key: "github",
    imgUrl: '/a/assets/images/devops/app-logo/github.svg',
    mandatoryFields: [{ fieldProperty: 'orgName', apiField: 'org_name', translatedLabel: 'fs.devops.organisation' }, { fieldProperty: 'repo', apiField: 'repo', shouldStoreInLocal: true, translatedLabel: 'fs.devops.repository' }],
    filterAPIerr: { unprocessable_entity : 'fs.devops.association.invalid_org_error', 'DO-FS-1008': 'fs.devops.exceptions.DO-FS-1008', invalid_pat: "fs.devops.association.invalid_pat" },
  },
  2 : {
    key: "azure_devops",
    imgUrl: "/a/assets/images/devops/app-logo/azure_devops.svg",
    mandatoryFields: [{ fieldProperty: 'orgName', apiField: 'org_name', disabled: true, translatedLabel: 'fs.devops.organisation' }, { fieldProperty: 'project', apiField: 'project', shouldStoreInLocal: true, translatedLabel: 'fs.integrations.time_entry_apps.project' }],
    filterAPIerr: { invalid_org_or_project : 'fs.devops.association.invalid_org_error', 'DO-FS-1008': 'fs.devops.exceptions.DO-FS-1008', invalid_pat: "fs.devops.association.invalid_pat" },
    learnQueryUrl: 'https://learn.microsoft.com/en-us/azure/devops/boards/queries/wiql-syntax?view=azure-devops'
  },
  3 : {
    key: 'jira',
    imgUrl: "/a/assets/images/devops/app-logo/jira.svg",
    mandatoryFields: [{ fieldProperty: 'hostName', apiField: 'host_name', disabled: true, translatedLabel: 'fs.devops.form.host_name' }, { fieldProperty: 'project', apiField: 'project', shouldStoreInLocal: true, translatedLabel: 'fs.integrations.time_entry_apps.project' }],
    filterAPIerr: { invalid_org_or_project: 'fs.devops.association.invalid_org_error' ,'DO-FS-1008': 'fs.devops.exceptions.DO-FS-1008' },
    learnQueryUrl: 'https://support.atlassian.com/jira-work-management/docs/use-advanced-search-with-jira-query-language-jql/'
  }
};

const PIPELINE_STATUS_MAP = {
  "Azure Devops": {
    inProgress: {
      text: 'fs.common.in_progress',
      badgeClass: 'ember-badge-blue'
    },
    canceling: {
      text: 'fs.common.in_progress',
      badgeClass: 'ember-badge-blue'
    },
    canceled: {
      text: 'fs.common.canceled',
      badgeClass: 'ember-badge-grey'
    },
    failed: {
      text: 'fs.form.attachfile.failed',
      badgeClass: 'ember-badge-error'
    },
    succeeded: {
      text: 'fs.common.succeeded',
      badgeClass: 'ember-badge-green'
    }
  }
}

const API_URLS = {
    CREATE_NEW_FIELD: `ws/${PRIMARY_WORKSPACE_DISPLAY_ID}/form_fields`,
    CHECK_MISSING_FIELDS: 'recipe_template_fields/missing_fields?template_key=',
    FIELD_MANAGER_URL: `/ws/${PRIMARY_WORKSPACE_DISPLAY_ID}/admin/form_fields/ticket#ticket_fields`,
    GET_APPLICATION_DETAILS: 'devops-platform/applications/details'
}

const ERROR_CODES = {
    DUPLICATE_FIELD: 'duplicate_field',
    REACHED_MAX_LIMIT: 'fields_max_limit'
}

const LANDING_PAGE_VIDEO_GUIDE = [{
        'videoUrl': 'https://fast.wistia.com/embed/iframe/3accy2efb4?rel=0&autoplay=1',
        'imageUrl': '/a/assets/images/devops/connection-video-sample.png',
        'title'   : 'fs.devops.sidebar.connection_guide'
    },{
        'videoUrl': 'https://fast.wistia.net/embed/iframe/a6l3cpf8gx?rel=0&autoplay=1',
        'imageUrl': '/a/assets/images/devops/recipe-video-sample.png',
        'title'   : 'fs.devops.sidebar.recipe_guide'
    }]

export {
    ENTITY_TYPES,
    DEVOPS_APPS_LIST_INFO,
    CONNECTIONS_INFO,
    RECIPES_INFO,
    fetchFormFields,
    fetchCredentialFormfields,
    formValidationSchema,
    DEVOPS_TOOLS,
    MKP_DEVOPS_MAPPING,
    DEVOPS_APPS,
    APP_MAP,
    FILTER_FIELDS,
    PIPELINE_STATUS_MAP,
    APP_IDS,
    existingCredentialFormValidationSchema,
    createConnectionTabs,
    addCredentialRadioOptions,
    IMPORT_EXPORT_SUPPORT_LINK,
    API_URLS,
    ERROR_CODES,
    LANDING_PAGE_VIDEO_GUIDE,
    HELP_VIDEOS
}
