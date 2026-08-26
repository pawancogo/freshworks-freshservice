window.userSoftwareUtils = {
	currentView: 3
};
userSoftwareUtils.bindEvents = function () {
	jQuery(document).off('.userSoftwares');

	jQuery(document).on('hidden.bs.modal', '#assign-software-modal', function (e) {
		jQuery('#application-list, #license-list').val('');
	});

	jQuery(document).on("click.userSoftwares", ".assign-dynamic-software", function (event) {
		jQuery(".assign-software-popup").click();
	})

	jQuery(document).on("click.userSoftwares", ".software-options", function (event) {
		event.preventDefault();
		var selectedOption = jQuery(this);
		jQuery('.software-options').removeClass("active")
		selectedOption.addClass('active');
		jQuery("#app-status-dropdown").text(selectedOption.text());
		userSoftwareUtils.currentView = parseInt(selectedOption.attr('data-option'));
		userSoftwareUtils.reloadDataTable();
	});

	jQuery(document).on("click.userSoftwares", "#app-status-dropdown", function (event) {
		if (!jQuery(".app-status-dropdown .active").length) {
			jQuery(".app-status-dropdown [data-option=" + userSoftwareUtils.currentView + "]").addClass('active');
		}
	});
	jQuery(document).on('click.userSoftwares', '#assign_sotware', function (e) {
		e.preventDefault();
		userSoftwareUtils.handlesoftwareSearchAutoComplete(jQuery("input.software-search"));
		var applicationSelect = jQuery('#application-list');
		var licenseSelect = jQuery('#license-list');
		licenseSelect.find('option').remove();
		licenseSelect.select2("enable", false);
		licenseSelect.append('<option value="" class="licence-placeholder">' + I18n.t('js_translations.software_request.choose_licence') + '</option>');
		licenseSelect.val("").trigger('change', true);
	});

	jQuery(document).on('change.userSoftwares', '#application-list', function (e) {
		e.preventDefault();
		var applicationID = jQuery(this).val();
		var licenseSelect = jQuery('#license-list');
		licenseSelect.find(".opts").remove();
		licenseSelect.val("").trigger('change', true);
		if (applicationID && licenseSelect.length) {
			privateApiAjax({
				url: API_V2_PATH + "/applications/" + applicationID + "/licenses?only_available=true&per_page=100",
				type: 'get',
				dataType: 'json',
				contentType: 'application/json',
				success: function (data) {
					var option = '';
					jQuery.each(data.licenses, function (index, license) {
						option += '<option class="opts" data-id=' + license.id + ' value="' + license.id + '">' + license.name + '</option>';
					});
					licenseSelect.append(option);
					licenseSelect.select2("enable", true).val("").trigger('change', true);
					licenseSelect.removeClass('disabled');
				},
				error: function (data) {
					toastr.error(I18n.t("js_translations.software_request.error_wrong"));
				}
			});
		}
	});


	jQuery(document).on('click.userSoftwares', "#assign-software-modal-submit", function (e) {
		e.preventDefault();
		var licenseID = jQuery('#license-list').val();
		var applicationID = jQuery('#application-list').val();
		var postData = {
			"application_users": [{
				"user_id": userSoftwareUtils.userId,
				"license_id": parseInt(licenseID)
			}]
		}
		privateApiAjax({
			url: API_V2_PATH + "/applications/" + applicationID + "/users",
			type: "POST",
			data: ItilUtil.jsonStringifyWrapper(postData),
			contentType: "application/json",
			success: function (data) {
				userSoftwareUtils.reloadDataTable();
				jQuery("#assign-software-modal").modal('hide');
				jQuery('#application-list, #license-list').val('');
				toastr.success(I18n.t("js_translations.software_request.assigned_success"));
			},
			error: function (err) {
				if (typeof (JSON.parse(err.responseText).application_users) !== 'undefined') {
					if (typeof (JSON.parse(err.responseText).application_users[0].errors[0].code) !== 'undefined') {
						var errorCode = JSON.parse(err.responseText).application_users[0].errors[0].code;
						errorCode == "application_user_present" ? toastr.error(I18n.t("js_translations.software_request.already_assigned")) : "";
						errorCode == "invalid_license_count" ? toastr.error(I18n.t("js_translations.software_request.no_license_msg")) : "";
					}
				} else {
					toastr.error(I18n.t("js_translations.software_request.error_assigning"));
				}
				jQuery("#assign-software-modal").modal("hide");
			}
		});
	});

	jQuery(document).on('click.userSoftwares', '.user-remove-app', userSoftwareUtils.openDeleteConfirmationModal);
}

userSoftwareUtils.initUserAppDataTable = function (status_id) {
	status_id = status_id || null;
	var tableHeader = [{
		"mData": "app_name"
	}, {
		"mData": "app_manager_name"
	}];
	var columnDef = [{
			aTargets: [0],
			fnRender: function (aaData, value) {
				var itemAssetLink = jQuery('<a/>').attr({
					target: '_blank',
					href: '/a/applications/' + aaData.aData.app_id
				}).text(value);
				return itemAssetLink[0].outerHTML;
			},
			sClass: 'usr-app-nm',
			sWidth: "80px",
			bSortable: false
		},
		{
			aTargets: [1],
			fnRender: function (aaData, value) {
				return value ? '<a class="user_name ellipsis" rel="contact-hover" data-contact-id="2" data-contact-url="/itil/requesters/'+aaData.aData.app_manager_id+'/hover_card" target="_blank" href="/users/'+aaData.aData.app_manager_id+'" data-original-title="" >'+ ItilUtil.escapeSpecialChars(value)+'</a>' :'-';
			},
			sClass: 'usr-name-link',
			bSortable: false
		}
	];
	if(userSoftwareUtils.showAddNewButton) {
		// This is needed only when remove action is shown.
		tableHeader.push({
			"mData": "app_id"
		});
		columnDef.push({
			aTargets: [2],
			fnRender: function (aaData, value) {
				var fieldValue = I18n.t("js_translations.software_request.revoke_access");
				var removeLink = jQuery('<a/>').attr({
					href: '#',
					class: 'user-remove-app',
					'data-app-id': value
				}).text(fieldValue);
				return (userSoftwareUtils.shouldVisibleAssign === 'true') ? removeLink[0].outerHTML : "";
			},
			sClass: 'usr-app-delete',
			bSortable: false
		});
	}
	var oTable = jQuery("table#user-app-data-table").dataTable({
		"sDom": "<'user-table-wrapper hide' <'user-app-top-nav'pi>t<'custom_paginate'p>>",
		"bProcessing": false,
		"sAjaxSource": API_V2_PATH + "/users/" + userSoftwareUtils.userId + "/applications",
		"bServerSide": true,
		"aoColumns": tableHeader,
		"aoColumnDefs": columnDef,
		"sAjaxDataProp": "application_users",
		"sPaginationType": "full_numbers",
		"bPaginate": true,
		"iDisplayLength": 20,
		"bAutoWidth": false,
		"bFilter": false,
		"oLanguage": {
			"sInfo": "_START_ - _END_ " + I18n.t('js_translations.common.of') + " _TOTAL_",
			"sInfoFiltered": "",
			"sEmptyTable": "",
			"oPaginate": {
				"sPrevious": "&#x25c0;",
				"sNext": "&#x25b6;",
				"sFirst": "",
				"sLast": ""
			}
		},
		"fnServerData": function (sSource, aoData, fnCallback) {
			var softwareListData = {};
			for (var i = 0, len = aoData.length; i < len; i++) {
				softwareListData[aoData[i].name] = aoData[i].value;
			}
			aoData = [{
					"name": "per_page",
					"value": softwareListData.iDisplayLength
				},
				{
					"name": "page",
					"value": (softwareListData.iDisplayStart / softwareListData.iDisplayLength + 1)
				}
			];
			if (status_id) {
				aoData.push({
					"name": "app_status_id",
					"value": status_id
				})
			}
			privateApiAjax({
				url: sSource,
				type: 'GET',
				data: aoData,
				dataType: 'json',
				contentType: 'application/json',
				success: function (json) {
					json.iTotalDisplayRecords = json.meta.count;
					fnCallback(json);
					var isEmpty = json.iTotalDisplayRecords == 0;
					jQuery('.user-table-wrapper').removeClass('hide');
					jQuery(".assign-model-wrap").removeClass("empty")
					jQuery('.user-app-table').toggleClass('hide', isEmpty);
					jQuery('.user-app-empty-state').toggleClass('hide', !isEmpty);
					if (isEmpty) {
						jQuery("#user-software .user-app-top-nav div").hide();
					}
					if (json.iTotalDisplayRecords < 20) {
						jQuery("#user-software .custom_paginate").hide();
					} else {
						jQuery("#user-software .user-app-top-nav div").show();
					}
					if (!jQuery(".assign-model-wrap").length && userSoftwareUtils.shouldVisibleAssign == 'true' && userSoftwareUtils.showAddNewButton) {
						jQuery(".user-app-top-nav").append('<span class="assign-model-wrap empty"><a href="#" class="assign-dynamic-software" ><i class="ficon-plus-0"></i> ' + I18n.t('js_translations.software_request.assign_software') + '</a></span>');
						jQuery(".assign-dynamic-software").toggle(userSoftwareUtils.currentView === 3);
					}
				}
			});
		}
	});
	return oTable;
}

userSoftwareUtils.reloadDataTable = function () {
	jQuery('.user-app-empty-state').addClass('hide');
	if (userSoftwareUtils.dataTable)
		userSoftwareUtils.dataTable.fnDestroy();
	userSoftwareUtils.dataTable = userSoftwareUtils.initUserAppDataTable(userSoftwareUtils.currentView);
}

userSoftwareUtils.removeAppFromUser = function () {
	var appId = jQuery('#itil_confirm_btn').data('app-id');
	privateApiAjax({
		url: API_V2_PATH + "/applications/" + appId + "/users?user_ids=" + userSoftwareUtils.userId,
		type: 'DELETE',
		dataType: 'json',
		contentType: 'application/json',
		success: function (data) {
			userSoftwareUtils.reloadDataTable();
			toastr.success(I18n.t("js_translations.software_request.removed_success"));
		},
		error: function (data) {
			toastr.error(I18n.t("js_translations.common.something_went_wrong"));
		}
	});
}

userSoftwareUtils.handlesoftwareSearchAutoComplete = function (domSelectorsoftwareSearch) {
	jQuery(".input.software-search").empty().trigger('change');
	domSelectorsoftwareSearch.select2('destroy');
	domSelectorsoftwareSearch.select2({
		dropdownCssClass: 'softwareSearch-search',
		containerCssClass: 'softwareSearch-search-container',
		minimumInputLength: 2,
		ajax: {
			url: API_V2_PATH + "/applications?filter=managed",
			dataType: 'json',
			data: function (params) {
				return {
					search_term: params
				};
			},
			results: function (data, params) {
				return {
					results: data.applications
				};
			}
		},
		placeholder: I18n.t("js_translations.software_request.choose_software"),
		allowClear: true,
		closeOnSelect: true,
		triggerChange: true,
		escapeMarkup: function (markup) {
			return markup;
		},
		minimumInputLength: 2,
		formatSelection: userSoftwareUtils.softwareSearchOption,
		formatResult: userSoftwareUtils.softwareSearchOption,
	})
}


userSoftwareUtils.openDeleteConfirmationModal = function (e) {
	e.preventDefault();
	// TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
	ItilUtil.createConfirmModal({
		"title": I18n.t("js_translations.software_request.revoke_access"),
		"backdrop": "static",
		"content": "<p>" + I18n.t("js_translations.software_request.revoke_confirmation") + "</p>",
		"width": "500",
		"classes": 'modal-medium',
		confirmCallback: userSoftwareUtils.removeAppFromUser
	});
	jQuery('#itil_confirm_btn').data('app-id', jQuery(this).data('app-id'));
}

userSoftwareUtils.softwareSearchOption = function (entity) {
	return "<div class='select2-result-softwareSearch clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-softwareSearch-email'>" + entity.name + "</span></div>";
}

userSoftwareUtils.init = function (obj) {
	userSoftwareUtils.shouldVisibleAssign = obj.shouldVisibleAssign;
	userSoftwareUtils.userId = obj.userId;
	userSoftwareUtils.showAddNewButton = obj.showAddNewButton;
	userSoftwareUtils.dataTable = userSoftwareUtils.initUserAppDataTable();
	userSoftwareUtils.bindEvents();
}