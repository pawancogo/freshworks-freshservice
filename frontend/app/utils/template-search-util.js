import { TEMPLATE_SEARCH_STRATEGIES } from 'freshservice/constants/template-search-strategies';

function _filterTemplatesByName(element, lowerTerm) {
	return element.options.filter((subElement) =>
		subElement.name.toLowerCase().includes(lowerTerm)
	);
}

function _createFilteredElement(element, lowerTerm) {
	return {
		...element,
		options: _filterTemplatesByName(element, lowerTerm),
	};
}

/**
 * Search templates by template name only (ITSM mode)
 * @param {string} term - Search term
 * @param {Object} templateOptions - Template options object
 * @returns {Array} Filtered template options
 */
function _searchByTemplateName(term, templateOptions) {
	const lowerTerm = term.toLowerCase() || '';
	const matchedOptions = templateOptions.options
		.filter((element) =>
			element.options.some((subElement) =>
				subElement.name.toLowerCase().includes(lowerTerm)
			)
		)
		.map((element) => {
			return _createFilteredElement(element, lowerTerm);
		});

	return matchedOptions;
}

/**
 * Search templates by workspace name and template name (MSP mode)
 * @param {string} term - Search term
 * @param {Object} templateOptions - Template options object
 * @returns {Array} Filtered template options
 */
function _searchByWSAndTemplateName(term, templateOptions) {
	const lowerTerm = term.toLowerCase() || '';
	const matchedOptions = [];

	for (const element of templateOptions.options || []) {
		const workspaceNameMatch = element.groupName?.toLowerCase().includes(lowerTerm);
		const templateNameMatch = element.options?.some((subElement) =>
			subElement.name.toLowerCase().includes(lowerTerm)
		);

		// Skip if no matches at all
		if (!workspaceNameMatch && !templateNameMatch) {
			continue;
		}

		if (workspaceNameMatch) {
			// Show all templates for matched workspace
			matchedOptions.push(element);
		} else {
			// Show only matching templates for non-matched workspace
			const filteredElement = _createFilteredElement(element, lowerTerm);
			if (filteredElement.options.length > 0) {
				matchedOptions.push(filteredElement);
			}
		}
	}

	return matchedOptions;
}

/**
 * Main search function that uses strategy pattern
 * @param {string} searchStrategy - Search strategy constant
 * @param {string} term - Search term
 * @param {Object} templateOptions - Template options object
 * @returns {Array} Filtered template options
 */
export function searchTemplates(searchStrategy, term, templateOptions) {
	switch (searchStrategy) {
		case TEMPLATE_SEARCH_STRATEGIES.SEARCH_BY_WORKSPACE_AND_TEMPLATE_NAME:
			return _searchByWSAndTemplateName(term, templateOptions);
		case TEMPLATE_SEARCH_STRATEGIES.SEARCH_BY_TEMPLATE_NAME:
		default:
			return _searchByTemplateName(term, templateOptions);
	}
}
