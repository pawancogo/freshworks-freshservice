var ChangeDetailsNoteVisibility = function(options) {
	jQuery('body').off('.change_notes_toggle');

	//Toggling Note visiblity
	jQuery("body").on("click.change_notes_toggle", "#toggle-note-visibility #toggle_note_dropdown_list li", function(e){
	    var ele = jQuery(e.target).hasClass("toggle_note_option") ? jQuery(e.target) : jQuery(e.target).closest("li");
	    var noteStatusVal = ele.data("filter") == "private";
	    jQuery("#toggle_note_value").prop("checked",noteStatusVal).trigger("change");
	});

	jQuery('body').on('change.change_notes_toggle', '#toggle-note-visibility input[type=checkbox]', function(ev){
	  	var currentElement = jQuery(this);
	    var note_submit_btn = currentElement.closest('form').find('#notes_submit');
	    var note_dropdown = jQuery("#toggle_note_dropdown_list");
	    var ele;
	    if(currentElement.is(':checked')) {
	      	ele = note_dropdown.find("li[data-filter='private']");
	      	note_submit_btn.val(note_submit_btn.attr('defaultText'));
	      	currentElement.val(1);
	    } else {
		    ele = note_dropdown.find("li[data-filter='public']");
		    note_submit_btn.val(note_submit_btn.attr('publicText'));
		    currentElement.val(0);
	    }   
	    note_dropdown.find("li,li a").removeClass("active");
	    ele.addClass("active").find("a").addClass("active");
	    jQuery("#note_vis_dropdown").find("span").text(ele.find(".note_type").text());//Updates the selected text
	    jQuery("#note_vis_dropdown .note_icon").removeClass("ficon-private ficon-public").addClass("ficon-"+ele.data("filter"));//Updates the selected icon
	    jQuery("#toggle_note_value_hidden").val(currentElement.val());
	});
	//End
};