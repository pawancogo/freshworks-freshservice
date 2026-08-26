import window from 'ember-window-mock';
import ENV from 'freshservice/config/environment';
import { validator, buildValidations } from 'ember-cp-validations';
import { COMPONENT_TYPES, TEXT_FIELD_MAX_LENGTH } from 'freshservice/constants/admin/status-page/common';
import { STATUS_PAGES_URLS } from 'freshservice/constants/app-components/status-page'
import { TEMPLATE_TYPES } from 'freshservice/constants/workspace/common';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

/**
 * Get service IDs from status page components
 * @param {Array} components - Status page components
 * @param {Boolean} useItamIds - If true, use external_entity_id (ITAM), else use external_display_id (legacy)
 * @returns {Array} Array of service IDs
 */
const _getServiceIds = (components, useItamIds = false) => {
    let serviceIds = [];
    components.forEach(component => {
        if(component.typeId === COMPONENT_TYPES.SERVICE) {
            // Use external_entity_id for ITAM services, external_display_id for legacy ITIL services
            const serviceId = useItamIds 
                ? component.settings?.external_entity_id 
                : component.settings?.external_display_id;
            
            if (serviceId) {
                serviceIds.push(Number.parseInt(serviceId));
            }
        }
        if(component.components) {
            serviceIds.push(..._getServiceIds(component.components, useItamIds));
        }
    });
    return serviceIds;
}

const _validateSave = (components, isValid) => {
    if(isValid) {
        components.forEach(component => {
            if(!component.validations.isValid) {
                isValid = false;
                return isValid;
            }
            if(component.components && isValid) {
                isValid = _validateSave(component.components ,isValid);
            }
        });
    }
    return isValid;
}

// TODO: revisit this implementation
const _dirtyCheck = (components, isDirty) => {
    if(!isDirty) {
        components?.forEach(component => {
            if(component.hasDirtyAttributes) {
                isDirty = true;
                return isDirty;
            }
            if(component.components && !isDirty) {
                isDirty = _dirtyCheck(component.components, isDirty);
            }
        });
    }
    return isDirty;
}

const _hasAnyDirtyGroupsOrServices = (groups, services) => {
    if(groups?.toArray()?.some(group => group.hasDirtyAttributes)) return true;
    return services?.toArray()?.some(service => (service.id >=0 && service.hasDirtyAttributes) || service.isDeleted);
}

const _hasDirtyServiceComponents = (components, groups, services) => {
    if(_dirtyCheck(components)) return true;
    return !!_hasAnyDirtyGroupsOrServices(groups, services);
}

const _rollback = (components) => {
    const componentsArray = components?.toArray();
    for(let i=0; i<componentsArray.length; i++) {
        if(componentsArray[i]?.components) {
            _rollback(componentsArray[i].components);
        }
        if(componentsArray[i]?.hasDirtyAttributes) {
            componentsArray[i].rollbackAttributes();
        }
    }
}

const _rollbackServicesAndGroups = (groups, services) => {
    groups.forEach((group) => {
        if(group.hasDirtyAttributes) {
            group.rollbackAttributes();
        }
    });

    services.forEach((service) => {
        if(service.hasDirtyAttributes) {
            service.rollbackAttributes();
        }
    })
}

const _setComponentPositions = (components, position = 1) => {
    components.forEach((component) => {
        component.position = position++;
        if(component.typeId === COMPONENT_TYPES.GROUP){
            _setComponentPositions(component.components);
        }
    });
}

const _deleteServiceComponents = (components) => {
    components.forEach((component) => {
        if(component.typeId === COMPONENT_TYPES.GROUP) {
            _deleteServiceComponents(component.components);
        }
        component.deleteRecord();
    });
}

const _removeService = (components, service) => {
    components?.forEach((component) => {
        if(component?.typeId === COMPONENT_TYPES.SERVICE) {
          if(component === service) {
            components.removeObject(service);
          }
        } else {
            _removeService(component?.components, service);
        }
      })
}

const _removeGroup = (components, group) => {
    components?.forEach((component) => {
        if(component?.typeId === COMPONENT_TYPES.GROUP) {
            if(component === group) {
                components.removeObject(group);
            } else {
                _removeGroup(component?.components, group);
            }
        }
    })
}

const _getComponentIds = (components) => {
    return components.map((component) => {
        const newComponentObject = { id: component.id, typeId: component.typeId };
        if(component.typeId === COMPONENT_TYPES.GROUP) {
            newComponentObject.components = _getComponentIds(component.components);
        }
        return newComponentObject;
    })
}

const _constructInitialServiceComponents = (componentIds, store) => {
    return componentIds.map((component) => {
        let newComponent = null;
        if(component.typeId === COMPONENT_TYPES.GROUP) {
            newComponent = store.peekRecord('status-group', component.id);
            newComponent.components = _constructInitialServiceComponents(component.components, store);
        } else {
            newComponent = store.peekRecord('status-service', component.id);
        }
        return newComponent;
    })
}

const _filterServiceComponents = (serviceComponents) => {
	return serviceComponents.filter((component) => {
		if (component.typeId === COMPONENT_TYPES.GROUP) {
			return !!_filterServiceComponents(component.components)?.length;
		}
		return true;
	});
}

const _hasSubgroup = (component) => {
    if(!component || component.typeId === COMPONENT_TYPES.SERVICE) return false;
    return component.components.some((comp) => comp.typeId === COMPONENT_TYPES.GROUP);
}

const _getSubgroupsFromComponent = (component) => {
    if(!component || component.typeId === COMPONENT_TYPES.SERVICE) return [];
    return component.components?.reduce((subgroups, comp) => {
        if(comp.typeId === COMPONENT_TYPES.GROUP) {
            subgroups.push(comp);
        }
        return subgroups;
    }, []) || [];
}

const _getSubgroupsFromServiceComponents = (serviceComponents) => {
    if(!serviceComponents) return []; // if serviceComponents is null value
    return serviceComponents.reduce((subgroups, comp) => subgroups.concat(_getSubgroupsFromComponent(comp)), []);
}

const SERVICE_COMPONENTS = {
    getSelectedServices: (services, components, useItamIds = false) => {
        const statusServiceIds = SERVICE_COMPONENTS.getStatusServiceIds(components, useItamIds);
        let selectedServices = [];
        services.forEach(service => {
            if(statusServiceIds.includes(Number.parseInt(service.id))) {
                selectedServices.push(service);
            }
        });
        return selectedServices;
    },
    getStatusServiceIds: (components, useItamIds = false) => {
        return _getServiceIds(components, useItamIds);
    },
    validateSave: (components) => {
        return _validateSave(components, true);
    },
    hasDirtyCheck: (components, groups, services) => {
        return _hasDirtyServiceComponents(components, groups, services);
    },
    rollback: (components) => {
        return _rollback(components);
    },
    setComponentPositions: (components) => {
        _setComponentPositions(components);
    },
    deleteServiceComponents: (components) => {
        _deleteServiceComponents(components);
    },
    removeService: (components, service) => {
        _removeService(components, service);
    },
    removeGroup: (components, group) => {
        _removeGroup(components, group);
    },
    getComponentIds: (components) => {
        return _getComponentIds(components);
    },
    rollbackServicesAndGroups: (groups, services) => {
        return _rollbackServicesAndGroups(groups, services);
    },
    hasSubgroup: (component) => {
        return _hasSubgroup(component);
    },
    getSubgroupsFromServiceComponents: (serviceComponents) => {
        return _getSubgroupsFromServiceComponents(serviceComponents);
    },
    constructInitialServiceComponents: (componentIds, store) => {
        return _constructInitialServiceComponents(componentIds, store);
    },
    filterServiceComponents: (serviceComponents) => {
        return _filterServiceComponents(serviceComponents);
    }
}

const hasStatusPageAccess = (
	currentAccount,
	currentUser,
	workspaces,
	workspaceId
) => {
	const canAccess =
		currentAccount.hasFeature('status_page') &&
		currentUser.hasAbility('manage_status_page_configs', workspaceId);
	const currentWorkspace = workspaces.getWorkspaceObjectById(workspaceId);
	const isITWorkspaceType =
		currentWorkspace.templateType === TEMPLATE_TYPES.it ||
		!currentWorkspace.businessWorkspace;
	return canAccess && isITWorkspaceType;
};

const serviceComponentsValidationJSON = {
		name(currentAccount) {
			return [
				validator('presence', {
					presence: true,
					ignoreBlank: true,
				}),
				validator('length', {
					min: 1,
					max: TEXT_FIELD_MAX_LENGTH,
				}),
			];
		},
    components: validator('has-many'),
    startDate: validator('presence', true)
};

const getValidationsByPropertyNames = (propertyNames = [], currentAccount) => {
    const validationJSON = propertyNames.reduce((validations, propName) => {
        let validator = serviceComponentsValidationJSON[propName];
				validator = typeof validator === 'function' ? validator(currentAccount) : validator;
        validations[propName] = validator;
        return validations;
    }, {});
    return buildValidations(validationJSON);
}

/**
 * Has Status Services customisation Link Attributes
 */

const configureStatusServicesLinkAttributes = () => {
    const prefix = `/${workspaceUrlPrefix(true)}`;
    if(prefix === '/') {
        return `target="_blank" rel="noopener noreferrer" href=${STATUS_PAGES_URLS.SERVICE_SETTINGS}`;
    }
    else {
        return `target="_blank" rel="noopener noreferrer" href=${prefix}${STATUS_PAGES_URLS.SERVICE_SETTINGS}`;
    }
}

/**
 * Extract the ID after the delimiter from a string.
 * @param {*} id - The value to extract from; non-string inputs are returned as-is.
 * @param {string} delimiter - The delimiter to split on (default: ':')
 * @returns {*} The substring after the delimiter if found; otherwise the original value.
 */
const extractIdAfterDelimiter = (id, delimiter = ':') => {
  if (!id || typeof id !== 'string') {
    return id;
  }
  return id.indexOf(delimiter) !== -1
    ? id.split(delimiter)[1]
    : id;
}

/**
 * Extract disruption/incident/maintenance numeric id from a compound route id.
 * Keeps id parsing logic centralized and readable at callsites.
 */
const getActualDisruptionId = (disruptionId, delimiter = ':') => {
	return extractIdAfterDelimiter(disruptionId, delimiter);
}
const workspaceIdFromUrl = () => {
	if(ENV.environment === 'test') return '';

	let match = window.location.pathname.match(/^\/ws\/(\d+)\//);
	return match ? match[1] : '';
};

export {
    SERVICE_COMPONENTS,
    hasStatusPageAccess,
    getValidationsByPropertyNames,
    configureStatusServicesLinkAttributes,
    extractIdAfterDelimiter,
    getActualDisruptionId,
    workspaceIdFromUrl
}
