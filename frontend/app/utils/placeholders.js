import { isEmpty } from '@ember/utils';
import { PLACEHOLDERS_CONFIG, PLACEHOLDERS_CONFIG_MODULE_NAME } from 'freshservice/constants/app-components/placeholders';

const getPlaceholders = function (categories, dynamicPlaceholders, intl) {
	let moduleLevelPlaceHolders = {};
	const placeholdersConfig = PLACEHOLDERS_CONFIG;
	categories.forEach(async (category) => {
		const categoryConfig = placeholdersConfig[category];
		if (!isEmpty(categoryConfig)) {
			if (categoryConfig.type === 'static') {
				const categoryConfigPlaceholders = categoryConfig.placeholders || [];
				moduleLevelPlaceHolders[category] = {
					name: category,
					label: intl.t(categoryConfig.labelKey),
					placeholders: categoryConfigPlaceholders.map((placeholderConfig) => {
						if (PLACEHOLDERS_CONFIG_MODULE_NAME[category]) {
							placeholderConfig.value = placeholderConfig.value.replace('<module>', PLACEHOLDERS_CONFIG_MODULE_NAME[category])
						}
						return {
							...placeholderConfig,
							label: intl.t(placeholderConfig.label)
						}
					})
				}
			} else if (categoryConfig.type === 'dynamic') {
				let categoryPlaceholdersGet = dynamicPlaceholders[category];
				let placeholdersList;
				if (categoryPlaceholdersGet) {
					let categoryPlaceholdersGetResponse = categoryPlaceholdersGet();
					placeholdersList = categoryPlaceholdersGetResponse?.then ? await categoryPlaceholdersGetResponse : categoryPlaceholdersGetResponse;
				}
				if (placeholdersList) {
					moduleLevelPlaceHolders[category] = placeholdersList;
				}
			}
		}
	})
	return moduleLevelPlaceHolders;
}

export { getPlaceholders }
