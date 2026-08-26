window.openApiV1DeprecationModal = function (options) {
	var portalHasV1Endpoint = options.portal_has_v1_endpoint;
	var workflowsHasV1Api = options.workflows_has_v1_api;
	var customAppHasV1Endpoint = options.custom_app_has_v1_enpoint;
	var noOfWorkflows = options.no_of_workflows;
	var apiV1Deprecated = options.api_v1_deprecated;
	var counter = 0;

	//Identify the module names having api v1 endpoint and maintaing a counter
	
	if (workflowsHasV1Api) counter ++;
	if (portalHasV1Endpoint) counter ++;
	if (customAppHasV1Endpoint > 0) counter ++;

	//Depict the modal body content according to the module types module_1 = workflow, module_2 = portal, module_3= apps
	function deprecatedModalBodyContent() {
		var deprecatedModule1 = workflowsHasV1Api
			? (apiV1Deprecated
				? I18n.t('js_translations.api_v1_deprecation.no_of_api_v1_workflows', { no_of_workflows: noOfWorkflows })
				: I18n.t('js_translations.api_v1_deprecation.workflows'))
			: portalHasV1Endpoint
				? I18n.t('js_translations.api_v1_deprecation.portal_customizations')
				: I18n.t('js_translations.api_v1_deprecation.custom_apps');
		
		var deprecatedModule2 = (workflowsHasV1Api && portalHasV1Endpoint)
			? I18n.t('js_translations.api_v1_deprecation.portal_customizations')
			: (!workflowsHasV1Api && portalHasV1Endpoint)
				? I18n.t('js_translations.api_v1_deprecation.custom_apps')
				: I18n.t('js_translations.api_v1_deprecation.custom_apps');
		
		var deprecatedModule3 = I18n.t('js_translations.api_v1_deprecation.custom_apps');

		var translationKey = apiV1Deprecated ? 'js_translations.api_v1_deprecation.deprecated_body_content_' : 'js_translations.api_v1_deprecation.deprecation_body_content_';
		if (counter > 0) {
			return I18n.t(translationKey + counter, {
				deprecated_module_1: deprecatedModule1,
				deprecated_module_2: deprecatedModule2,
				deprecated_module_3: deprecatedModule3
			});
		}
	}

	//Add the buttons inside the footer list to navigate
	function deprecatedModalFooterButtonListItems() {
		if (workflowsHasV1Api) { jQuery('#deprecated-footer-button-list').append("<li class='active'> <a href='automators'>" + I18n.t('js_translations.api_v1_deprecation.take_to_workflows') + "</a></li>"); }
		if (portalHasV1Endpoint) { jQuery('#deprecated-footer-button-list').append("<li> <a href='/account/edit'>" + I18n.t('js_translations.api_v1_deprecation.take_to_portal') + "</a></li>"); }
		if (customAppHasV1Endpoint > 0) { jQuery('#deprecated-footer-button-list').append("<li> <a href='/integrations/applications#custom_apps'>" + I18n.t('js_translations.api_v1_deprecation.take_to_custom_apps') + "</a></li>"); }
	}

	function hasV1DeprecationRemindLaterExpired() {
		var today = moment(new Date);
		var showV1DepModalAfter = localStorage.getItem("show-v1-deprecation-modal-after");
		if(showV1DepModalAfter){
			var remindLaterDateArr = showV1DepModalAfter.split('-');
			var showAfterDate = moment(new Date(remindLaterDateArr[2], remindLaterDateArr[1]-1, remindLaterDateArr[0]));
			if(today.isSame(showAfterDate) || today.isAfter(showAfterDate)){//today is the 7th day or is after 7 days since last 'remind me later' btn click
					return true;
			}
			return false;//within 7 days of don't remind period
		}
		return true;//no remind me later date set
	}

	if (hasV1DeprecationRemindLaterExpired()) {
		// TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
		ItilUtil.createConfirmModal({
			title: "",
			backdrop: "static",
			keyboard: "false",
			close_label: I18n.t('js_translations.api_v1_deprecation.do_it_later'),
			content: (apiV1Deprecated) ? "<div class='modal-title'>" + I18n.t('js_translations.api_v1_deprecation.immediate_action_required') + "</div><div><div class='fs-banner error'><div class='banner-content'>" + I18n.t('js_translations.api_v1_deprecation.error_message') + "</div></div></div><div class='modal-content'>"+ deprecatedModalBodyContent() + "</div><div class='bottom-content'>"+I18n.t('js_translations.api_v1_deprecation.deprecated_update_note')+"</div>" :
			"<div class='modal-title'>" + I18n.t('js_translations.api_v1_deprecation.immediate_action_required') + "</div><div><div class='fs-banner warning'><div class='banner-content'>" + I18n.t('js_translations.api_v1_deprecation.warning_message') + "</div></div></div><div class='modal-content'>" + deprecatedModalBodyContent() + "</div><div class='bottom-content'>"+I18n.t('js_translations.api_v1_deprecation.update_note')+"</div>",
			width: "560px",
			height: "550px",
			classes: "api-v1-deprecation-modal modal-medium",
			submitClass: 'hide',
			cancelCallback: function () {
				localStorage.setItem("show-v1-deprecation-modal-after", moment(new Date).add('days',(apiV1Deprecated) ? 1 : 7).format('DD-MM-YYYY'));
			},
			templateFooter: counter > 1 ? "<div class='modal-footer'><div class='pull-right buttons_container'><span class='btn-group dropdown'><button class='btn btn-primary dropdown-toggle' data-toggle='dropdown'>"+ (workflowsHasV1Api ? I18n.t('js_translations.api_v1_deprecation.take_to_workflows'): I18n.t('js_translations.api_v1_deprecation.take_to_portal'))+"<span class='caret'></span></button><ul class='dropdown-menu' id='deprecated-footer-button-list' style='display: none;'></ul></span></div></div>" :
				(portalHasV1Endpoint) ? "<div class='modal-footer'><a href='/account/edit' class='btn btn-primary pull-right'>"+ I18n.t('js_translations.api_v1_deprecation.take_to_portal')+"</a></div>" :
					(workflowsHasV1Api) ? "<div class='modal-footer'><a href='automators' class='btn btn-primary pull-right'>" + I18n.t('js_translations.api_v1_deprecation.take_to_workflows') + "</a></div>" :
					"<div class='modal-footer'><a href='/integrations/applications#custom_apps' class='btn btn-primary pull-right'>" + I18n.t('js_translations.api_v1_deprecation.take_to_custom_apps') + "</a></div>"	
		});
	}

	// Call Add buttons list function once modal is createed and add active class to first element
	if (jQuery('#deprecated-footer-button-list').length > 0) {
		deprecatedModalFooterButtonListItems();
		jQuery('#deprecated-footer-button-list li:first-child').addClass('active');
	};
}