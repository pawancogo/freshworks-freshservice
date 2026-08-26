// TODO: Check if prefix partials with underscore(_) eliminates the need to register partials

(function() {
	var partials = HBSUtils.getTemplates('portal-builder/partials');

	for (var partial in partials) {
		Handlebars.registerPartial(partial, partials[partial]);
	}
})();