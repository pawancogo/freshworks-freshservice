import { MODULE_TYPES, JOURNEY_REQUEST_ACTIVITY_TYPE } from 'freshservice/constants/dashboard/widget-library';

function transformFilters(filters, moduleType, intl) {
  if (moduleType === MODULE_TYPES.journeys) {
    return transformFiltersForJourneys(filters, intl);
  }
  return filters;
}

function transformCategoryOptions(categoryOptions, selectedFilter, moduleType) {
  if (moduleType === MODULE_TYPES.journeys) {
    return transformCategoryOptionsForJourneys(categoryOptions, selectedFilter);
  }
  return categoryOptions;
}

function transformCategoryOptionsForJourneys(categoryOptions, selectedFilter) {
  const isActivityView = selectedFilter?.sub_module_type === JOURNEY_REQUEST_ACTIVITY_TYPE;
  return categoryOptions?.filter((option) => 
    isActivityView ? option.type === JOURNEY_REQUEST_ACTIVITY_TYPE : !option.type
  ) || [];
}

function transformFiltersForJourneys(filters, intl) {
  let journeyRequestFilters = [];
    let journeyActivityFilters = [];

    filters.forEach((filter) => {
      if (filter.sub_module_type === JOURNEY_REQUEST_ACTIVITY_TYPE) {
        journeyActivityFilters.push(filter);
      } else {
        journeyRequestFilters.push(filter);
      }
    });

    let groupedFilters = [];
    if (journeyRequestFilters.length) {
      groupedFilters.push({
        groupName: intl.t('fs.modules.Journey-requests'),
        options: journeyRequestFilters
      });
    }
    if (journeyActivityFilters.length) {
      groupedFilters.push({
        groupName: intl.t('fs.modules.Journey-request-activities'),
        options: journeyActivityFilters
      });
    }
    return groupedFilters;
}

export { transformFilters, transformCategoryOptions };