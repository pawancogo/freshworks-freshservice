(function () {
	'use strict';

	/**
	 * Customization Overrides Loader
	 * Handles the loading and execution of customization overrides across different modules
	 */
	function customizationOverridesLoader() {
		if (!window.customizationOverrides) return;
		
		for (var overrideKey in window.customizationOverrides) {
			var customOverride = window.customizationOverrides[overrideKey];
			executeOverride(customOverride);
		}
	}

	function executeOverride(customOverride) {
		if (!customOverride) return;
		customOverride.shouldRender() && customOverride.render();
	};

	customizationOverridesLoader();
})();