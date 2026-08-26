
ticksymbol = "<span class='ticksymbol'></span>";

jQuery(".ca_text").text(jQuery("#folder1").text());

jQuery("div.list-page-table-header").on("change", "#responses-select-all", function(ev) {
	jQuery("#responses").find("input[type=checkbox]")
						.prop("checked", jQuery(this).prop("checked"))
						.trigger('change');
	jQuery("#responses").trigger('click');
});

jQuery('#canned-response-delete-menu, #canned-response-move-menu').on('click', function(event) {
	event.preventDefault();
	if (event.target.getAttribute('data-type') === "canned-response-menu") {
		// handles click events on the canned response menu items
		var $crSelectAll = jQuery("#responses-select-all");
		if ($crSelectAll.checked) {
			// unselects the select all checkbox
			$crSelectAll.click();
		}

		// unselects any checkbox in the canned response list thats already selected
		jQuery('#ca_res_form .selected_resp input[type=checkbox]').click();

		var selectedCrCheckbox = event.target.closest('tr').querySelector('input[type=checkbox]');
		if (!selectedCrCheckbox.checked) {
			// checks the checkbox for the specific response
			// this is to ensure that the response is selected when the menu is clicked
			selectedCrCheckbox.click();
		}
		var menuActionId = event.target.getAttribute('id');
		// determine which menu action to invoke
		var targetElementId = menuActionId === 'canned-response-delete-menu' ? '#admin_canned_response_submit' : '#move';
		
		// Trigger click event on the target Button
		jQuery(targetElementId).click();
	}
})

jQuery("#responses").click(function(event) {
			var checkStatus = jQuery('#resp-boxes :checked').length;
            if (checkStatus > 0) 
            {
                jQuery('#move, #admin_canned_response_submit').removeAttr('disabled');
                jQuery("#move_to_folder").show();
                if(folder_id == pfolder_id)
                {
                	jQuery("#visibility").show();
                }
                else
                {
                	jQuery("#visibility").hide();
                }
            } 
            else 
            {
                jQuery('#move, #admin_canned_response_submit').attr('disabled', 'disabled');
            }
});

jQuery("td#resp-boxes").on("change", "input[type=checkbox]", function(){
	if (jQuery(this).prop('checked'))
		jQuery(this).parent().parent().addClass('selected_resp');
	else
		jQuery(this).parent().parent().removeClass('selected_resp');
	jQuery('#responses-select-all').prop('checked', jQuery('#responses :checkbox:checked').length == jQuery('#responses :checkbox').length);
});

jQuery('ul.custom-tabs').on("click", "[data-folder]", function() {
	folder_id=jQuery(this).data('folder');
	jQuery('#responses-select-all').removeAttr('disabled');
	makeFolderActive(folder_id);
});

var makeFolderActive = function(folder_id) {
	url = ca_path+folder_id;
	jQuery('#folder-controls').removeClass('custom-folder');

	if(!jQuery('[data-folder='+folder_id+']').hasClass('default-folder'))
		jQuery('#folder-controls').addClass('custom-folder');
	jQuery('#move, #admin_canned_response_submit').attr('disabled', 'disabled');
	jQuery('#folder_edit_form').attr('action', url);
	jQuery(".catch").find('.ticksymbol').remove();
	jQuery('.catch').removeClass('selected-folder');
	jQuery('[data-folder='+folder_id+']').prepend(ticksymbol).addClass('selected-folder');
	var tes = jQuery('[data-folder='+folder_id+']').text();
	jQuery(".ca_text").text(unescapeHtml(tes));	
	jQuery('#admin_canned_responses_folder_name').val(jQuery('[data-folder='+folder_id+']').data('name'));
	if(jQuery('#responses-select-all').prop("checked"))
		jQuery('#responses-select-all').click();
}

jQuery("ul.custom-tabs").on("click", ".default-folder", function() {
	jQuery('#folder-controls').css('visibility', 'hidden');
});

jQuery('.ca-resp-folder-header').on('mouseover', function() {
	if(jQuery('#folder-controls').hasClass('custom-folder')) {
		jQuery('#folder-controls').css('visibility', 'visible');
	}
}).on('mouseout', function() {
	if(jQuery('#folder-controls').hasClass('custom-folder')) {
		jQuery('#folder-controls').css('visibility', 'hidden');
	}
})
jQuery('.vertical-tab-nav .workspace-item').click(function(){
	jQuery(this).toggleClass('collapsed');
	jQuery(this).siblings('div').toggle();
});
makeFolderActive(folder_id);
