
/**
 * LegacyAssetsDeferManager
 *  - Loads the deferred legacy assets based on the 'frontend-app-loaded' event from ember/react-pages
 *
 * @param {Object} options {styles:{vars, urls}}, scripts:{vars, urls}}
 *
 * Used by 'app/views/layouts/shared/_legacy_assets_defer_handler.html.erb'
 */
 function LegacyAssetsDeferManager(options) {
	this.options = options;

	var callback = function () {
		console.log(`LOG: ['frontend-app-loaded']:: Event received in Legacy <<`);
		this.loadDeferredLegacyAssets({ source: 'event callback'});
	};

	console.log(`LOG: ['frontend-app-loaded']:: Event hooked and ready in Legacy <<`);
	window.addEventListener('frontend-app-loaded', callback.bind(this), { once: true });
}

LegacyAssetsDeferManager.prototype = {
	constructor: LegacyAssetsDeferManager,

	/**
	 * @public
	 */
	hasDeferredLegacyAssetsLoaded: function () {
		return (window.deferredLegacyStylesLoaded && window.deferredLegacyScriptsLoaded);
	},

	/**
	 * @public
	 */
	loadDeferredLegacyAssets: function (options) {
		console.log('LOG: Invoking loadDeferredLegacyAssets() from ' + options.source);

		this._loadDeferredLegacyStyles(this.options.styles);
		this._loadDeferredLegacyScripts(this.options.scripts);
		this._loadDeferredLegacyPrefetches(this.options.prefetches);
	},

	// type = 'scripts' | 'styles'
	_addToDOM: function (type, data) {
		var target = type === 'styles' ? 'head' : 'body';
		var documentTarget = document[target];

		jQuery(documentTarget).append(data);
	},

	_loadDeferredLegacyPrefetches: function (legacyPrefetchEls) {
		var canLoad = !window.deferredLegacyPrefetchesLoaded;
		canLoad && this._addToDOM('styles', legacyPrefetchEls);
	},

	_loadDeferredLegacyStyles: function (legacyStyleEls) {
		var canLoad = !window.deferredLegacyStylesLoaded;
		canLoad && this._addToDOM('styles', legacyStyleEls);
	},

	_loadDeferredLegacyScripts: function (legacyScriptEls) {
		var canLoad = !window.deferredLegacyScriptsLoaded;
		canLoad && this._addToDOM('scripts', legacyScriptEls);
	}
};
