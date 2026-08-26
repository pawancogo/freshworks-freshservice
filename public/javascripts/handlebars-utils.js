/**
 *  @author: Vignesh Kumar <vignesh.kumar@freshworks.com>
 *
 *  Utility functions for Handlebars
 */

!(function(){

	window.HBSUtils = window.HBSUtils || {};

	/**
	 * Returns a HBS template for the given file path
	 * 
	 * @param  {String} file File path
	 * @return {String} 	 File template string if found, otherwise 'undefined'
	 */
	HBSUtils.getTemplate = function(file) {
		return window.HandlebarsTemplates && window.HandlebarsTemplates[file];
	};

	/**
	 * Returns the handlebars templates from the given folder path
	 * 
	 * @param  {String} folder Folder path
	 * @return {Object}        Templates in the given folder, otherwise all templates - {'catalog_categories': f(), 'sticky_header': f(), ... }
	 * @usage 		           HBSUtils.getTemplates('employee_onboarding')
	 */
	HBSUtils.getTemplates = function(folder, globals) { 
		folder = (folder && folder.slice(-1) !== '/') ? (folder+'/') : folder;
		if(!folder) return window.HandlebarsTemplates;
		var templates = {};
		jQuery.each(window.HandlebarsTemplates, function(template, templateFn) {
			if (template.indexOf(folder) === 0) {
                templates[template.replace(folder, '')] =  globals ? HBSUtils._renderParamterizedTemplate.bind(null, window.HandlebarsTemplates[template], globals) : window.HandlebarsTemplates[template];
            }
		});
		return templates;
	};

    /**
	 * Returns the handlebars templates appending the actual context with additional global variables - Private function for HBSUtils.getTemplates
	 * 
	 * @param  {Function}   template    Template function
     * @param  {Object}     global      Global Object for Templates
     * @param  {Object}     context     Local Context Object for Templates
	 * @return {Object}     File template string
	 */
    HBSUtils._renderParamterizedTemplate = function(template, global, context){
        context = context || {};
        return template.call(null, Object.assign(context, global));
    }

    /**
     * Returns the handlebars partials from the given folder path
     *
     * @param  {String} folder Folder path
     * @return {Object}        Partials in the given folder if found, otherwise all partials  - {'_category_item': f(), '_checklist_item_template': f(), ... }
     * @usage 		           HBSUtils.getTemplates('employee_onboarding')
     */
    HBSUtils.getPartials = function(folder) {
        folder = (folder && folder.slice(-1) !== '/') ? (folder+'/') : folder;
        if(!folder) return window.Handlebars.partials;
        var partials = {};
        jQuery.each(window.Handlebars.partials, function(partial, partialFn) {
            if (partial.indexOf(folder) === 0) {
                partials[partial.replace(folder, '')] = window.Handlebars.partials[partial];
            }
        });
        return partials;
    };

    // Utils
    var toPascalCase = function(s){ return s.replace(/(\_[a-z])/g, function($1){return $1.toUpperCase().replace('_','');}); }; // '_foo_bar' --> 'FooBar'
    var toLowerCase = function(s){ return s.toLowerCase(); };															       // 'FOO' --> 'foo'
    var toCamelCase = function(s){ return toPascalCase(s).replace(/^\w/, toLowerCase); };									   // 'FooBar' --> 'fooBar'
    var nameSuffixer = function(obj, suffix){ // obj : getTemplates() or getPartials() object
        jQuery.each(obj, function(k, v){
            var name = toCamelCase(k);
            name = name.endsWith(suffix) ? name : (name + suffix);
            obj[name] = v;
            delete obj[k];
        });
    };

    /**
     * Returns the handlebars templates from the given folder path,
     * with each file name camel-cased & suffixed with 'Template'.
     *
     * @param {String}   folder  Folder path of the module ( given folder path is considered '/public/hbs-templates/folder-path')
     * @param {String}   [suffix='Template']
     * @returns {Object} {'catalogCategoriesTemplate': f(), 'stickyHeaderTemplate': f(), ... }
     */
    HBSUtils.getSuffixedTemplates = function(folder, suffix) {
        var _templates = HBSUtils.getTemplates(folder);
        nameSuffixer(_templates, suffix || 'Template');
        return _templates;
    };

    /**
     * Returns the handlebars partials from the given folder path,
     * with each file name camel-cased (from snake_cased) & suffixed with 'Partial'.
     *
     * @param {String}   folder
     * @param {String}   [suffix='Partial']
     * @returns {Object} {'categoryItemPartial': f(), 'checklistItemTemplatePartial': f(), ... }
     */
    HBSUtils.getSuffixedPartials = function(folder, suffix) {
		var _partials = HBSUtils.getPartials(folder);
		nameSuffixer(_partials, suffix || 'Partial');
		return _partials;
	};


})();