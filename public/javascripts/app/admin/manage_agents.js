/*
*
* For contracting agent list and modal in agent roles page
*
*/

/*
* Note : Add-agent (along with select2 functionalities) and remove-agent functionality has been
* removed as a part of the access control epic and will be developed/modified in a more user efficient manner.
* These code are removed instead of commenting to avoid junk buid up. Please refer the PR for future references.
* Ticket no : Freshrelease => FS-26764
* PR no : 4230
*/
(function($){
	var roleId,
			allAgents,
			currentRoleAgents,
			allOtherRoleAgents,
			agentCount

	jQuery(document).on('click', '.add-agent span.popup',function(){
		var data = $(this).data();
		roleId = data.roleid;
		agentCount = $(this).attr("data-agentcount")
		jQuery("#custom_role_dialog")[0].click();
		popupContent(data.title,agentCount);
		jQuery("#manage-agents .agent-list-container").addClass('sloading');
		fetchData();
	});

	function popupContent(name, agentcount) {
		jQuery("#manage-agents .agent-title").text(name);
		jQuery("#manage-agents .modal-title").html('<span>'+agents_key+'</span> (<span id="roles-count">'+agentcount+'</span>)');
	}

	function fetchData(){
		jQuery.ajax({
			url: '/admin/roles/get_users_list',
			data: { id: roleId },
			dataType: 'JSON',
			type: 'GET',
			success: function(data){
				currentRoleAgents = data.role_users;
				allOtherRoleAgents = data.technicians;
				constractAgentTable(currentRoleAgents);
			}
		});
	}

	function constractAgentTable(currentRoleAgents){
		var localAgent = JST["app/admin/templates/agent_table_list"]({
			data: currentRoleAgents
		});
		jQuery("#manage-agents .agent-list-container").html(localAgent);
		jQuery("#manage-agents .agent-list-container").removeClass('sloading');
	}

	jQuery('body').on('hidden.bs.modal', "#manage-agents",function(){
		jQuery('.agent-list-table').remove();
	});

})(jQuery)