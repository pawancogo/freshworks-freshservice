/*
Issue: Setting non-matching value on select element gives null, instead of first option in 1.9+ version.
Fix: To bring back this behaviour as per 1.8.3 version, took changes form jQuery's old PR and 
the 3.x version method was overriden here
https://github.com/jquery/jquery/pull/1191/files
*/
jQuery.valHooks.select.set = function( elem, value ) {
	var values = jQuery.makeArray( value );

	jQuery(elem).find("option").each(function() {
		this.selected = jQuery.inArray( jQuery(this).val(), values ) >= 0;
	});

	if ( !values.length ) {
		elem.selectedIndex = -1;
	}
	return values;
}
