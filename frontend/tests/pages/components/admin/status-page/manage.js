import {
	collection,
  create
} from 'ember-cli-page-object';

import inputField from 'freshservice/tests/pages/components/ui-components/form-field';

const addGroupServiceContainer = (scopeName) => {
  return {
    scope: scopeName,
    dropdownTrigger: {
      scope: '.add-services-groups-trigger'
    },
    dropdownItems: collection('.basic-dropdown-item')
  }
}

const serviceContainer = {
  scope: '.add-service',
  workspaceFilter: {
    scope: '.workspace-filter-dropdown',
    label: {
      scope: 'label'
    },
    dropdown: {
      scope: '.ember-power-select-trigger'
    },
    searchInput: {
      scope: '.ember-power-select-search-input'
    },
    options: collection('.ember-power-select-option')
  },
  inputContainer: {
    scope: '.search-input-container',
    selectAll: {
      scope: '.select-all'
    },
    items: collection('.list-item', {
      checkBox: {
        scope: 'input[type="checkbox"]'
      },
      name: {
        scope: 'label'
      }
    }),
    footer: {
      scope: '.dropdown-footer',
      save: {
        scope: '[data-test-id="submit"]'
      },
      cancel: {
        scope: '[data-test-id="cancel"]'
      }
    }
  }
};

const servicesSection = {
  scope: '.status-page-services-section',
  addBtn: {
    scope: '.add-service-btn'
  }
};

export default create({
  manage: {
    scope: '.status-page-manage-section',
    header: {
      scope: '.service-settings-header',
      title: {
        scope: '.title-normal'
      }
    }
  },
  emptyMessage: {
    scope: '.empty-states .empty-message'
  },
  addServiceGroup: addGroupServiceContainer('.empty-add-groups-services'),
  addService: {...serviceContainer},
  addGroup: {
    scope: '.add-group-container',
    groupInput: {
      scope: '.group-name > input'
    },
    subgroups: collection('.sub-group-section', {
      services: {...servicesSection},
      subgroupInput: {
        scope: '.sub-group-name > input'
      }
    }),
    addServiceGroup: addGroupServiceContainer('.add-groups-services-container'),
    addService: {...serviceContainer},
    services: {...servicesSection},
    submitActions: {
      scope: '.submit-group-actions',
      save: {
        scope: '[data-test-id="save"]'
      },
      cancel: {
        scope: '[data-test-id="cancel"]'
      }
    }
  },
  componentList: {
    scope: '.status-pg-service-group',
    content: {
      scope: '.list-body',
      serviceItems: collection('.list-type-1.level-1', {
        name: {
          scope: '.service-cell:eq(0)'
        },
				serviceInput: {
					scope: '[data-test-field-name="name"]',
					...inputField
				},
				editServiceBtn: {
					scope: '.btn-icon'
				},
				workspaceLogo: {
					scope: '.service-cell .ws-icon, .service-cell .ws-logo'
				}
      }),
      groupItems: collection('.list-type-2.level-1', {
        name: {
          scope: '[data-test-id="group-name"]:eq(0)'
        },
        serviceItems: collection('.list-type-1.level-2', {
          name: {
            scope: '.service-cell:eq(0)'
          }
        }),
        subgroupItems: collection('.list-type-2.level-2', {
          name: {
            scope: '[data-test-id="group-name"]'
          },
          serviceItems: collection('.list-type-1.level-3', {
            name: {
              scope: '.service-cell'
            }
          })
        })
      })
    }
  },
  footer: {
    scope: '#status-page-footer',
    save: {
      scope: '[data-test-id="save"]'
    },
    cancel: {
      scope: '[data-test-id="cancel"]'
    }
  },
  confirmationModal: {
    scope: '.cancel-confirmation-modal',
    header: {
      scope: '.ember-modal-header',
      title: {
        scope: '.title'
      }
    },
    footer: {
      scope: '.ember-modal-footer',
      submit: {
        scope: '[data-test-id="modal-submit"]'
      }
    }
  },
	editServiceModal: {
		scope: '.status-page-edit-service-components',
		form: {
			scope: '[data-test-field-name="status-page-edit-form"]',
			serviceName: {
				scope: '[data-test-field-name="name"]',
				...inputField
			},
		},
		footer: {
			scope: '.ember-modal-footer',
			submitBtn: {
				scope: '.form-button--submit'
			}
		}
	}
});
