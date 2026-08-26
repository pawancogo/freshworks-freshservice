/**
 * Performance optimized wrapper for select2.js plugin
 */
(function ($){
    "use strict";

    /* -- 1. Save reference to the original select2.js plugin */
    var _SELECT2 = $.fn.select2;

    /* -- 2. Create FS specific custom select2 version */
    $.fn.select2 = function() {
        "use strict";

        // Prepare params
        var args = Array.prototype.slice.call(arguments, 0);
        var _self = $.extend(true, {}, this);
        var arg = args[0];

        // Perf hack #1: Remove the redundant incoming param.
        if(typeof arg === "object" && arg["domhelperName"]) {
            delete arg["domhelperName"];
        }

        // Perf hack #2: Avoid redundant select2 initializations with same input configuration.
        // As per analysis, 'minimumResultsForSearch == 10' is the most commonly used input config.
        var initWithSearchResultConfigOnly = (typeof arg === "object") && (Object.keys(arg).length === 1)
                                                && (arg.minimumResultsForSearch === 10);
        if (initWithSearchResultConfigOnly) {
            _self = [];
            this.each(function (i, el) {
                var $el = $(el);
                if(!$el.data("select2")){ // skip inited; collect un-inited.
                    _self.push($el.get(0));
                }
            });
            // All the source elements are inited already. Just return the original context back for chaining.
            if (_self.length === 0) {
                return this;
            }
        }

        // Now pass the filtered un-initialized source elements for the actual select2 initialization.
        return _SELECT2.apply($(_self), arguments);
    };

    /* -- 3. Reassigning properties available from old version to new one. Ex: jQuery.fn.select2.defaults, ... */
    Object.keys(_SELECT2).forEach(function (key) {
        $.fn.select2[key] = _SELECT2[key];
    });

})(jQuery);