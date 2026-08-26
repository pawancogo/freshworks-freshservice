var PlaceholdersParserUtil = {
	ModuleNameTranslationMap: {
		service_item: I18n.t('js_translations.workflow_apps.service_item')
	},

	parsePlaceholderOptions: function (options) {
		var self = this;
		if (Array.isArray(options)) {
			return options.map(function (item) {
				// format for the placeholder array as [placeholder_value, label, tooltipHelpText, field_name, {nested: [same as placeholder array]}];
				var placeholderItem = { placeholder: item[0], name: item[1], id: item[3] };
				if (item[4] && item[4].nested && item[4].nested.length > 0) {
					placeholderItem.subOptions = self.parsePlaceholderOptions(item[4].nested);
				}
				return placeholderItem;
			});
		}

		return [];
	},

	convertPlaceholdersToHash: function (legacyPlaceholdersData) {
		var self = this;
		var parsedPlaceholder = [];

		Object.entries(legacyPlaceholdersData).forEach(function ([key, options]) {
			if (Array.isArray(options)) {
				var config = { id: key, name: self.ModuleNameTranslationMap[key] || key };
				var options = self.parsePlaceholderOptions(options);
				if (options.length > 0) {
					config.options = options;
					parsedPlaceholder.push(config);
				}
			}
		});

		return parsedPlaceholder;
	}
};
