window.Workspace = ProtoClass.create({
	initialize: function(wsAccountData) {
		this.wsAccountData = wsAccountData;
		this.wsAccountData.current_workspace_id = parseInt(this.wsAccountData.current_workspace_id);
		this.isMSP = wsAccountData.is_msp;
		this.accountPlayGod = wsAccountData.is_play_god;
		this.isWSPlayGod = wsAccountData.is_play_god || wsAccountData.has_manage_ws_privilege;
		this.shouldGetUpdatedWSData = true;
		this.shouldGetUpdatedTemplateData = true;
		this.workspaceSwitcherData = {};
		this.hasSandbox = wsAccountData.has_sandbox_account;
		this.disableWSCreateSb = wsAccountData.is_single_workspace_mode && this.hasSandbox
		this.isSandbox = wsAccountData.is_sandbox_account;
		this.createdWorkspaces = [];
		this.totalWorkspaces;
		this.allTemplates;
		this.$body = jQuery('body');
		this.account_name = I18n.t('js_translations.workspace.header.create_workspace');
		this.nextStepPoints = ['1','2','3'];
		jQuery('#workspace-switcher-container').html(HBSUtils.getTemplate('workspace/switcher')({
			account_name: this.account_name,
			account_logo: wsAccountData.logo_url,
			nextStepPoints: this.nextStepPoints
		}));
		// switcher_introduction is not applicable for MSP
		if(!this.isMSP && this.accountPlayGod) {
			this.$body.append(HBSUtils.getTemplate('workspace/switcher_introduction')(workspaceDetails.switcherIntroduction));
		}
		// switcher_menu & feedback-form are not applicable for MSP
		if(!this.isMSP && this.isWSPlayGod) {
			jQuery('#workspace-switcher-container').append(HBSUtils.getTemplate('workspace/switcher_menu')({isWSPlayGod: this.isWSPlayGod})).append(HBSUtils.getTemplate('workspace/feedback-form')());
		}
		this.$switcherMenuOptionsContainer = jQuery('#switcher-menu-options');
		this.$workspaceSwitcherContent = jQuery('#workspace-switcher-content');
		this.$workspaceSwitcherContent.html(HBSUtils.getTemplate('workspace/switcher_content')({
			showSwitcherMenu: !this.isMSP && this.isWSPlayGod,
			showTemplates: !this.isMSP && this.accountPlayGod,
			hasSandbox: this.hasSandbox,
			isSandbox: this.isSandbox,
			wsAccountData: wsAccountData
		}));
		this.$searchWorkspacesContainer = this.$workspaceSwitcherContent.find('.ws-switcher-search-container');
		this.$createdWorkspacesContainer = this.$workspaceSwitcherContent.find('#created-workspaces');
		this.$templateWorkspacesContainer = this.$workspaceSwitcherContent.find('#template-workspaces');
		this.$createWorkspaceModal = jQuery('#create-workspace-modal');
		this.$switcherLoader = this.$workspaceSwitcherContent.find('.loader-container');
		this.blankWorkspace;
		this.maxWorkspacesLimit = wsAccountData.max_workspaces_limit;
		this.createLimitBannerCount = wsAccountData.max_workspaces_limit - 5;
		this.selectedRequestersAsAdmins = [];
		this.isTrialAccount = account_attributes.account_type == 'trial';
		this.$switcherBtn = jQuery('#workspace-switcher-menu > .nav-trigger');
		this.requesterLicenseMapping = {};
		this.wsMigrationPopupCount = 0;
		this.migrateWSPopTriggeredOnce = false;
		this.feedbackContainer = jQuery('#feedback-form-container');
		this.feedbackForm = jQuery('#feedback-form');
		this.feedbackMsg = jQuery("#ws-feedback-msg");
		this.migrationGuides = {
			'isYourWSPopupShown': 'your_workspace',
			'isOnboardingInfoPopupShown': 'business_team',
			'isManageWorkspaceShown': 'manage_workspace',
			'isLearnMoreWsShown': 'learn_more_ws'
		};
		
		if(wsAccountData.wsPreferences.isDraftWSModalShown === false) {
			this.getWorkspacesData();
		}

		if (this.isMSP) {
			this.$workspaceSwitcherContent.find('.try-freshservice-div').hide();
			jQuery('#global-settings-btn').toggleClass('selected-ws', WorkspaceStrategiesUtils.GLOBAL_WORKSPACE_ID == wsAccountData.current_workspace_id);
		}

		this.bindEvents();
	},
	/**
	 * This method takes container as input
	 * This method add an element at the bottom of the container
	 * This method will listen to intersection observer and call the callback function when the element is in view with offset of 200px, w.r.t viewport of the container
	 */
	initInfiniteScroll: function(container) {
		if(this.infiniteScrollInitialized) {
			return;
		}
		var _this = this;
		var observer = new IntersectionObserver(function(entries) {
			if(entries[0].isIntersecting) {
				_this.loadMoreWorkspaces();
				// Don't unobserve the element, as it is needed when search is happened
			}
		}, { root: container, rootMargin: '700px' });
		var veryCloseObserver = new IntersectionObserver(function(entries) {
			if(entries[0].isIntersecting) {
				_this.loadMoreWorkspaces();
				// Don't unobserve the element, as it is needed when search is happened
			}
		}, { root: container, threshold: 0 });
		var $loadMore = jQuery('<div class="load-more-workspaces"></div>')[0];
		container.append($loadMore);
		observer.observe($loadMore);
		veryCloseObserver.observe($loadMore);
		this.infiniteScrollInitialized = true;
	},
	/**
	 * This method will remove active workspace nodes from the DOM,but not the observer node
	 * This method will reset the lastLoadedPage to 0
	 * This method will call the loadMoreWorkspaces method to load the active workspaces
	 */
	resetAndLoadActiveWorkspaces: function(onLoadCB) {
		let _this = this;
		this.lastLoadedPage = 0;
		this.totalPages = 0;
		// If there is a pending request, then cancel it
		if(this.isWSRequestInProgress()) {
			this.activeWSRequest.abort();
			this.activeWSRequest = null;
		}
		this.$createdWorkspacesContainer.addClass('re-loading');
		this.loadMoreWorkspaces(function() {
			onLoadCB && onLoadCB();

			if(_this.totalPages > 1) {
				// If the scroll is at bottom and there are more pages to load, move scroll a bit up
				let isScrollAtBottom = _this.$workspaceSwitcherContent[0].scrollTop + _this.$workspaceSwitcherContent[0].clientHeight >= _this.$workspaceSwitcherContent[0].scrollHeight;
			
				if (isScrollAtBottom) {
					// Set scrollTop just enough to fire to veryCloseObserver intersection observer
					_this.$workspaceSwitcherContent[0].scrollTop = _this.$workspaceSwitcherContent[0].scrollTop - 10;
				}
			}
		}, true);
	},
	isWSRequestInProgress: function() {
		return this.activeWSRequest && ( this.activeWSRequest.readyState != 4 && this.activeWSRequest.statusText !== 'abort' );
	},
	/**
	 * This method will construct the URL based on current loaded page and total pages
	 * This method will call the API to get the next page data
	 * This method will append the next page data to the current page
	 * This method will update the current page number
	 */
	loadMoreWorkspaces: function(onLoadCB, bReset) {
		var _this = this;
		// If all the pages are loaded, then return false. If _this.lastLoadedPage is 0, then continue to load the first page (search query updated)
		if((_this.lastLoadedPage !== 0) && (_this.lastLoadedPage >= _this.totalPages)) {
			return false;
		}

		// If the previous request is still in progress, then return true
		if (this.isWSRequestInProgress()) {
			return true;
		}

		// Call the API to get the next page data
		this.activeWSRequest = privateApiAjax({
			url: API_V2_PATH+'/users/'+_this.wsAccountData.current_user_id+'/workspaces',
			type: 'GET',
			data: {
				q: _this.query,
				page: _this.lastLoadedPage + 1,
				per_page: _this.wsAccountData.ws_switcher_page_size
			},
			success: jQuery.proxy(function(response){

				if (bReset) {
					// Remove workspace nodes from the DOM
					jQuery('.active-workspaces>a').remove();
				}
				this.activeWSRequest = null;

				// Handle the empty state
				let isEmptyState = _this.lastLoadedPage === 0 && response.workspaces.length === 0;
				let query = _this.query || '';
				_this.handleEmptyState(isEmptyState, query.length > 0);

				// If the response is empty, then there is no need of any DOM manipulation
				if(isEmptyState) {
					return;
				}

				response.workspaces.forEach(function(ws){ ws.hideWsName = true; });
				// Append the next page data to the current page
				_this.$createdActiveWorkspacesContainer.append(HBSUtils.getTemplate('workspace/active_workspaces')({
					createdWorkspaces: response.workspaces,
					currentWorkspaceId: _this.wsAccountData.current_workspace_id,
					isWSPlayGod: _this.isWSPlayGod,
					isMSP: _this.isMSP,
				}));

				ItilUtil.handleEllipsis(_this.$createdActiveWorkspacesContainer);

				// Update the current page number
				_this.lastLoadedPage++;
				_this.totalPages = response.meta && response.meta.total_pages || 1;

			}, _this),
			error: function() {
				this.activeWSRequest = null;
			},
			complete: function() {
				onLoadCB && onLoadCB();
				_this.$createdWorkspacesContainer.removeClass('re-loading');
				_this.adjustActionContentWidth();
			}
		});
		return true;
	},
	adjustActionContentWidth: function() {
		let action_content = this.$workspaceSwitcherContent.find('.action-contents');
		// Width of action content should always be same as the width of created workspaces container
		// Width of created workspaces changes when there is a scrollbar.
		if (this.$createdActiveWorkspacesContainer.width() === 0 ) {
			// There is very rare case that the width of created workspaces is 0. Very difficult to reproduce
			// but in that case, we need to wait for the width to be set
			// and then set the width of action content
			setTimeout(() => {
				this.adjustActionContentWidth();
			}, 100);
		} else {
			action_content.css('width', this.$createdActiveWorkspacesContainer.width() + 'px');
		}
	},
	positionSwitcherMenu: function (show, eventType) {
		if (jQuery('#feedback-modal-backdrop').length > 0) return;
	
		var $switcherMenuBtn = this.$workspaceSwitcherContent.find('#switcher-menu-btn');
	
		if (eventType === 'click') {
			if (!show) {
			  this.showAndAlignMenu();
			  return;
			}

			this.$switcherMenuOptionsContainer.hide();
			$switcherMenuBtn.removeClass('active-btn');
			return;
		  }

		if (eventType === 'scroll' && this.$switcherMenuOptionsContainer.is(':visible')) {
			this.showAndAlignMenu();
		}
	},
	showAndAlignMenu: function () {
		var $switcherMenuBtn = this.$workspaceSwitcherContent.find('#switcher-menu-btn');
		var elementPosition = $switcherMenuBtn.offset();
		var containerOffset = jQuery('#workspace-switcher-content').offset();
	
		var infoPosition = {
			top: elementPosition.top - containerOffset.top + $switcherMenuBtn[0].offsetHeight,
			left: elementPosition.left - containerOffset.left
		};
		if (ItilUtil.isRTL) {
			infoPosition.visibility = 'hidden';
		}
		this.$switcherMenuOptionsContainer.css(infoPosition).show();
		if (ItilUtil.isRTL) {
			infoPosition = {
				left: (elementPosition.left + $switcherMenuBtn[0].offsetWidth) - this.$switcherMenuOptionsContainer[0].offsetWidth,
				visibility: 'visible'
			};
			this.$switcherMenuOptionsContainer.css(infoPosition);
		}
		$switcherMenuBtn.addClass('active-btn');
	},
	getWorkspacesData: function() {
		this.$createdWorkspacesContainer.empty();
		this.$switcherLoader.removeClass('hide');
		if(this.isWSPlayGod) {
			var $createNewWorkspace = jQuery('#switcher-menu-options #create-new-workspace');
			$createNewWorkspace.addClass('hide');
		}
		let data = {
			per_page: this.wsAccountData.ws_switcher_page_size
		};

		if (this.isMSP && this.query) {
			data.q = this.query;
		}
		privateApiAjax({
			url: API_V2_PATH+'/users/'+this.wsAccountData.current_user_id+'/workspaces',
			type: 'GET',
			data: data,
			success: jQuery.proxy(function(response){
				this.createdWorkspaces = response.workspaces;
				this.totalWorkspaces = this.createdWorkspaces.length;
				this.createdWorkspaces.forEach(function(ws){ ws.hideWsName = true; });
				this.$createdWorkspacesContainer.html(HBSUtils.getTemplate('workspace/created_workspaces')());
				this.$createdActiveWorkspacesContainer = this.$createdWorkspacesContainer.find('.active-workspaces');
				this.$createdActiveWorkspacesContainer.append(HBSUtils.getTemplate('workspace/active_workspaces')({
					createdWorkspaces: this.createdWorkspaces,
					currentWorkspaceId: this.wsAccountData.current_workspace_id,
					isWSPlayGod: this.isWSPlayGod,
					isMSP: this.isMSP,
				}));

				// Intialize the infinite scroll
				if (response.meta && response.meta.total_pages && response.meta.total_pages > 1) {
					this.serverSearchEnabled = true;
					this.lastLoadedPage = 1;
					this.totalPages = response.meta.total_pages;
					this.$workspaceSwitcherContent.addClass('infinte-scroll');
					this.initInfiniteScroll(this.$workspaceSwitcherContent[0]);
				}
				
				this.$switcherLoader.addClass('hide');
				ItilUtil.handleEllipsis(this.$createdWorkspacesContainer);
				this.$workspaceSwitcherContent.find('.gs-btn-container').toggleClass('hide', this.isMSP ? false : this.wsAccountData.is_single_workspace_mode);
				this.adjustActionContentWidth();

				// Logic is not applicable for MSP
				if (!this.isMSP) {
					this.$switcherMenuOptionsContainer.find('#create-new-workspace').toggleClass('create-btn-disabled', (this.totalWorkspaces >= this.maxWorkspacesLimit || (this.wsAccountData.is_single_workspace_mode && this.hasSandbox) || this.isSandbox));
					if(this.accountPlayGod){
						this.shouldGetUpdatedTemplateData = true;
						$createNewWorkspace.removeClass('hide');
					}
					if(this.wsAccountData.wsPreferences.isDraftWSModalShown == false) {
						jQuery('#ws-create-success').click();
						this.setWorkspacePopupInteractionData({ isDraftWSModalShown: true });
					} else {
						this.guideWorkspace(true, this.wsAccountData.wsPreferences);
					}
				}
			}, this)
		});
	},
	getTemplatesData: function (templateType) {
		this.$templateWorkspacesContainer.empty();
		this.$switcherLoader.removeClass('hide');
		this.workspaceSwitcherData = {};
		privateApiAjax({
			url: API_V2_PATH+'/workspaces/meta',
			type: 'GET',
			success: jQuery.proxy(function(workspaceData){
				var exploreWorkspaces = [];
				var exploreWSTemplateViewState = this.getExploreWSTemplateViewState();
				this.allTemplates = [];
				// get uncreated workspaces for the quick add workspace section
				workspaceData.unselected_workspaces.forEach(function(workspaceCode){
					if(workspaceData.templates[workspaceCode]) {
						exploreWorkspaces.push(jQuery.extend({}, workspaceData.templates[workspaceCode], workspaceDetails.exploreWorkspaces[workspaceCode]));
					}
				});
				this.workspaceSwitcherData = {
					exploreWorkspaces: exploreWorkspaces,
					workspaceInteractionData: workspaceData.workspace_interaction_data,
					accountAdmins: workspaceData.account_admins,
					businessFunction: workspaceData.business_function,
					businessAgentAddon: workspaceData.business_agent_addon,
					availableLicenses: workspaceData.available_licenses,
					ba_addon_banner: window.ba_addon_trial_allowed,
					businessWorkspaceClass: window.business_workspace ? 'business_ba_trial_addon_activation_banner' : 'it_ba_trial_addon_activation_banner'
				};
				if(this.accountPlayGod && (!workspaceData.workspace_interaction_data.remove_templates) && exploreWorkspaces.length > 0) {
					this.$templateWorkspacesContainer.html(HBSUtils.getTemplate('workspace/template_workspaces')(this.workspaceSwitcherData));
					this.$templateWorkspacesContainer.toggleClass('collapsed', exploreWSTemplateViewState);
					this.$workspaceSwitcherContent.find('.ws-suggested').toggleClass('hide', exploreWSTemplateViewState);
					this.$workspaceSwitcherContent.addClass('show-templates');
				} else {
					this.$workspaceSwitcherContent.removeClass('show-templates');
				}
				this.$workspaceSwitcherContent.find('.try-freshservice-div').hide();

				if(!this.$createdWorkspacesContainer.is(':empty')) {
					this.$switcherLoader.addClass('hide');
				}

				jQuery('#global-settings-btn').toggleClass('selected-ws', workspaceData.global_workspace_id == this.wsAccountData.current_workspace_id);

				// use allTemplate in list page which appear before create workspace page
				for(var workspaceName in workspaceData.templates) {
					if(workspaceName != 'blank_template') {
						this.allTemplates.push(jQuery.extend({}, workspaceData.templates[workspaceName], workspaceDetails.exploreWorkspaces[workspaceName], { is_esm_cloud_type: this.wsAccountData.is_esm_cloud_type }));
					}
				}
				this.blankWorkspace = jQuery.extend({}, workspaceData.templates.blank_template, {template_type: 'blank_template', logo_id: 0, isSandbox: this.wsAccountData.is_sandbox_account,  hasSandbox: this.hasSandbox});
				let templateData = { all_templates: this.allTemplates, blank_template: this.blankWorkspace };
				if(jQuery('#create-workspace-modal-content').length) {
					jQuery('#create-workspace-modal-content > div').html(HBSUtils.getTemplate('workspace/templates')(templateData));
				} else {
					this.$createWorkspaceModal.html(HBSUtils.getTemplate('workspace/templates')(templateData));
				}
				if(templateType) {
					var selectedWorkspace = this.workspaceSwitcherData.exploreWorkspaces.find(function(ws){ return ws.template_type === templateType });
					this.showWSTemplate(selectedWorkspace);
				}
			}, this),
			error: jQuery.proxy(function(){
				this.$switcherLoader.addClass('hide');
			}, this)
		});
	},
	createWorkspace: function(wsData, successHandler) {
		var _this = this;
		privateApiAjax({
			url: API_V2_PATH+'/workspaces',
			type: 'POST',
			dataType: 'json',
			data: ItilUtil.jsonStringifyWrapper(wsData),
			success: successHandler,
			error: function(err){
				var createError = JSON.parse(err.responseText);
				var nameError = createError.errors.find(function(errorObj){ return errorObj.field == 'name'; });
				var $workspaceCreate = _this.$createWorkspaceModal.find('.workspace-create');
				var $switcherWSPreview = _this.$createWorkspaceModal.find('.switcher-ws-preview');
				_this.$createWorkspaceModal.find('.workspace-loader').addClass('hide');
				if($workspaceCreate.length) {
					_this.$createWorkspaceModal.find('#create-workspace-modal-content').addClass('ws-with-footer');
					$workspaceCreate.removeClass('hide');
				} else if($switcherWSPreview.length) {
					$switcherWSPreview.removeClass('hide');
				}
				if(nameError && nameError.code == 'duplicate_value') {
					if($workspaceCreate.length) {
						_this.nameDuplicateError();
					} else if($switcherWSPreview.length) {
						_this.handleWorkspaceTemplateNameChange(true);
					}
				} else {
					toastr.error(createError.errors[0].message || I18n.t('js_translations.something_went_wrong_msg'), '', _this.getToasterOptions());
				}
			}
		});
	},
	handleWorkspaceTemplateNameChange: function(shouldShowContainer) {
		if(shouldShowContainer) {
			this.$createWorkspaceModal.find('#duplicate-name-warning').fsBanner({
				content: I18n.t('js_translations.workspace.duplicate_name_warning'),
				canClose: false,
				type: 'warning'
			});
		}			  
		this.$createWorkspaceModal.find('.switcher-ws-preview .workspace-details').toggleClass('ws-backdrop', shouldShowContainer);
		this.$createWorkspaceModal.find('#ws-name-change-container').toggleClass('hide', !shouldShowContainer);
		this.$createWorkspaceModal.find('.create-template-workspace').toggleClass('disabled', shouldShowContainer);
		jQuery('#create-workspace-modal-content').addClass('ws-with-footer');
	},
	getToasterOptions: function() {
		return { target: this.$body.hasClass('ember-application-body') ? '#ember-body-content' : '#body-container', timeOut: 5000 };
	},
	nameDuplicateError: function() {
		toastr.error(I18n.t('js_translations.workspace.workspace_name_taken'), '', this.getToasterOptions());
	},
	checkWorkspaceExistWithSameName: function(wsName){
		var isWorkspaceExistWithSameName = this.createdWorkspaces.find(function(workspace) {
			return workspace.name == wsName;
		});
		if(isWorkspaceExistWithSameName) {
			this.nameDuplicateError();
			return true;
		} else {
			return false;
		}
	},
	removeSwitcherIntro: function() {
		if(this.$body.hasClass('switcher-info-open')) {
			this.$body.removeClass('switcher-info-open');
			jQuery('#ws-switcher-backdrop').remove();
			jQuery('#switcher-introduction').hide();
		}
	},
	handleWorkspaceCreation: function(workspace){
		window.location.href = '/ws/'+workspace.id+'/admin/home';
	},
	handleQuickAddWSCreation: function(wsData) {
		var _this = this;
		var $workspacePreview = jQuery('.workspace-preview');
		var templateType = wsData.template_type || wsData.templateType;
		var templateData = _this.getWorkspaceTemplate(templateType);
		jQuery('#create-workspace-modal-content').removeClass('ws-with-footer');
		this.$createWorkspaceModal.append(HBSUtils.getTemplate('workspace/loader')());
		$workspacePreview.addClass('hide');
		var successHandler = function (response) {
			if(window.location.href.includes('/a/admin/workspaces')) {
				// dispatch event to ember page to update the state of workspaces
				document.dispatchEvent(new CustomEvent('workspaceCreated', {detail: jQuery.extend({}, response, { template_type: wsData.template_type })}));
			}
			++_this.totalWorkspaces;
			_this.shouldGetUpdatedWSData = true;
			_this.shouldGetUpdatedTemplateData = true;
			$workspacePreview.remove();
			_this.handleWorkspaceCreation(response);
		}
		var requestData = {
			workspace: {
				name: wsData.name,
				description: '',
				state: 'draft',
				template_type: templateType,
				preferences: { logo_id: ItilUtil.randomNumFromInterval(1,9), logo_icon: templateData ? templateData.logo_icon : '' },
				restricted: false,
				primary: false,
				workspace_logo: {}
			},
			meta: {
				seed_data: true,
			}
		};
		this.createWorkspace(requestData, successHandler);
	},
	getWorkspaceLogo: function(templateType, imageId) {
		if(!['all_purpose', 'blank_template'].includes(templateType)) {
			return {
				content: ItilUtil.getBase64Image(this.$createWorkspaceModal.find(imageId)[0]),
				content_content_type: 'image/png',
				content_file_name: templateType+'.png'
			};
		}
		return {};
	},
	showWSTemplate: function(selectedWorkspace) {
		this.$createWorkspaceModal.find('.workspace-templates').addClass('hide');
		var templateData = Object.assign(JSON.parse(ItilUtil.jsonStringifyWrapper(selectedWorkspace)), {isSwitcherEvent: true, hasSandbox: this.hasSandbox, isSandbox: this.isSandbox, isSingleWsMode: this.wsAccountData.is_single_workspace_mode, isProOrEnterprise: (isProPlan || isEnterprisePlan), isEsmCloudType: this.wsAccountData.is_esm_cloud_type });
		this.$createWorkspaceModal.find('.workspace-loader').remove();
		this.$createWorkspaceModal.append(HBSUtils.getTemplate('workspace/preview')(templateData));
		setTimeout(function(){
			jQuery('#create-workspace-modal-content').scrollTop(0);
			ItilUtil.handleEllipsis('#ws-tabs');
		},300);
		var $addWSBtn = jQuery('button.create-template-workspace');
		if(this.totalWorkspaces >= this.maxWorkspacesLimit) {
			jQuery('#preview-ws-limit-reached-banner').fsBanner({
				content: I18n.t('js_translations.workspace.ws_count_info', {wsLimit: this.maxWorkspacesLimit}),
				canClose: false,
				type: 'warning'
			});
			$addWSBtn.addClass('disabled');
		}
		$addWSBtn.data(templateData);
		this.$createWorkspaceModal.find('.workspace-preview .workspace-details .ws-header .ws-it-function').toggleClass('hide', selectedWorkspace && selectedWorkspace.template_type != 'it');
		this.$createWorkspaceModal.find('.workspace-preview .workspace-details .ws-header .ws-business-function').toggleClass('hide', selectedWorkspace && selectedWorkspace.template_type == 'it');
	},
	workspaceAdminsFieldInit: function(workspaceDetails) {
		var _this = this;
		var $businessFunctionDropdown = jQuery('#ws-business-function');
		var ticketTypePrefixEl = jQuery('.example-prefix .type');
		var isBlankWorkspace = workspaceDetails.template_type == 'blank_template';
		var onWorkspaceAdminSelect = function() {
			var canHandleLicense = (!isBlankWorkspace || (isBlankWorkspace && $businessFunctionDropdown.val()));
			if(canHandleLicense) {
				_this.handleRequesterLicenseAddition((isBlankWorkspace ? $businessFunctionDropdown.val() : workspaceDetails.template_type), workspaceDetails);
			}
		}
		var initialUser = {
			id: this.wsAccountData.current_user_id,
			text: this.wsAccountData.current_user_name,
			value: this.wsAccountData.current_user_name,
			email: this.wsAccountData.current_user_email,
			is_agent: this.wsAccountData.current_user_is_agent
		};
		workspaceUtils.addWorkspaceAdminsField('#workspace_admins_field', onWorkspaceAdminSelect, false, initialUser, { isITtemplate: workspaceDetails.isITtemplate });
		if(!isBlankWorkspace) {
			workspaceUtils.addWorkspaceCreateBanners(workspaceDetails.template_type, workspaceDetails.isBusinessAgentLicenseInAccount, '#requester-addition-info');
		}
		
		var ticketTypeFormat = function(option, container) {
			return '<div class="ticket-type">' + option.text + '<span class="prefix"> (#' + window.ticketTypesPrefixMap[option.id] + ')</span><div>';
		}
		var defaultTicketType = window.wsTemplateTicketTypesMap[workspaceDetails.template_type];
		jQuery('[name="ws-ticket-type"]').select2({
			containerCssClass: 'ticket-type-width',
			dropdownCssClass: 'ticket-type-dropdown',
			specialFormatting: true,
			formatResult: ticketTypeFormat,
			formatSelection: ticketTypeFormat,
			minimumResultsForSearch: -1
		}).select2('val', defaultTicketType).on("change", function(e) {
			e.added && ticketTypePrefixEl.text(window.ticketTypesPrefixMap[e.added.id]);
		});
		ticketTypePrefixEl.text(window.ticketTypesPrefixMap[defaultTicketType]);
	},

	handleRequesterLicenseAddition: function(templateType, workspaceDetails) {
		this.selectedRequestersAsAdmins = workspaceUtils.handleLicenseAddition(templateType, jQuery('#workspace_admins_field').select2('data'), this.workspaceSwitcherData.availableLicenses, this.workspaceSwitcherData.businessAgentAddon);
		
		this.licenseTypes = this.getLicenseTypes(templateType);
		this.setLicenseTypeForRequesters();
		
		jQuery('#requester-addition-info, #ws-requesters-header').toggleClass('hide', this.selectedRequestersAsAdmins.length == 0);
		if(workspaceDetails.template_type == 'blank_template') {
			workspaceUtils.addWorkspaceCreateBanners(templateType, workspaceDetails.isBusinessAgentLicenseInAccount, '#requester-addition-info');
		}

		this.reRenderRequestersListWithLicenseSelect();
	},
	reRenderRequestersListWithLicenseSelect() {
		var $requestersListContainer = jQuery('#ws-selected-requesters');

		$requestersListContainer.html(
			HBSUtils.getTemplate('workspace/requesters_list_with_licenses')({
				selectedRequestersAsAdmins: this.selectedRequestersAsAdmins,
				licenseTypes: this.licenseTypes
			})
		);

		if(this.selectedRequestersAsAdmins.length > 0) {

			var _this = this;

			jQuery('.requester-license-dropdown').select2({
				containerCssClass: 'license-type-dropdown',
				dropdownCssClass: 'license-type-dropdown-content',
				minimumResultsForSearch: 10,
				formatResult: function(option) {
					var element = jQuery(option.element[0]);
					return '<div class="license-type"><span class="type">' + option.text + '</span>'
						+ '<p class="desc">' + element.data("desc") + '</p></div>';
				}
			}).on('change', function(event) {
				var userId = +event.target.attributes['data-user-id']['value'];
				
				var user = _this.selectedRequestersAsAdmins.find(function(requester) { return requester.id === userId });
				var licenseType = _this.licenseTypes.find(function(type) { return type.id === event.val });

				var prevSelectedLicense = _this.requesterLicenseMapping[userId];
				user.license = _this.requesterLicenseMapping[userId] = licenseType;

				_this.licenseTypes.forEach(function(type) {
					// day passess count is not updated. (Will be handled when agents login)
					if(!type.occasional) {
						// reducing 1 from the current selected and adding 1 to previous selected.
						_this.updateAvailableLicenseCount(type, type === licenseType ? -1 : type === prevSelectedLicense ? 1 : 0);
					}
				});

				_this.reRenderRequestersListWithLicenseSelect();
			});
		}
	},
	getLicenseTypes(templateType) {
		var availableLicenses = this.workspaceSwitcherData.availableLicenses;

		var licenseTypes = [];

		var isBusinessOptionVisible = this.workspaceSwitcherData.businessAgentAddon && templateType !== 'it';
		if(isBusinessOptionVisible) {
			var businessFullTime = this.getLicenseType(BUSINESS_FULLTIME, availableLicenses.business_licenses, !availableLicenses.business_licenses);

			licenseTypes.push(businessFullTime);
		}

		var itFullTime = this.getLicenseType(IT_FULLTIME, availableLicenses.technical_licenses, !availableLicenses.technical_licenses);

		var itOccasional = this.getLicenseType(IT_OCCASIONAL, availableLicenses.day_passes, false);

		licenseTypes.push(itFullTime, itOccasional);

    return licenseTypes;
	},
	getLicenseType(src, availableLicenseCount, disabled) {
		var licenseType = JSON.parse(ItilUtil.protoJSONStringify(src));	// To deep copy to not change the source license object.

		licenseType.display_name = this.workspaceSwitcherData.businessAgentAddon ? I18n.t(licenseType.display_name) : I18n.t(licenseType.display_name_unless_biz_addon);
		licenseType.initial_license_count = availableLicenseCount;
		licenseType.available_license_count = availableLicenseCount;
		licenseType.available_license_text = this.getAvailableLicenseText(availableLicenseCount, src.typeText);
		licenseType.disabled = disabled;

		return licenseType;
	},
	updateAvailableLicenseCount(licenseType, updateCount) {
		if(updateCount) {
			var initial_license_count = licenseType.initial_license_count;
			var available_license_count = licenseType.available_license_count;

			if(initial_license_count && 
				!(available_license_count === initial_license_count && updateCount > 0)
			) {
				var resultCount = available_license_count + updateCount;
				licenseType.available_license_count = resultCount > initial_license_count ? initial_license_count : resultCount < 0 ? 0 : resultCount;
			}

			licenseType.disabled = !licenseType.isUnlimited && !licenseType.available_license_count;
			licenseType.available_license_text = this.getAvailableLicenseText(licenseType.available_license_count, licenseType.typeText);
		}
	},
	getAvailableLicenseText(count, type) {

		// Todo: handle unlimited cases
		var available = count && (count + ' ') || '';
		
		var prefix = count > 1 ? 'multiple_' : count === 1 ? '' : 'no_';

		return '(' + available + I18n.t('js_translations.license.text.' + prefix + type + '_available') + ')'; 
	},
	setLicenseTypeForRequesters: function() {
		var _this = this;
		var mappingIds = Object.keys(this.requesterLicenseMapping || {});
		this.selectedRequestersAsAdmins.forEach(function(requester) {

			var selectedLicense = _this.requesterLicenseMapping[requester.id];
			selectedLicense = selectedLicense && _this.licenseTypes.find(function(type) { return type.id === selectedLicense.id });
			
			if(selectedLicense) {
				requester.license = _this.requesterLicenseMapping[requester.id] = selectedLicense;
			} else {
				// newly selected requester.
				requester.license = _this.requesterLicenseMapping[requester.id] = _this.licenseTypes.find(function(type) { return !type.disabled }); // firstAvailalbeLicense
			}
			
			// removing requester id who is still selected.
			mappingIds.splice(mappingIds.findIndex(function(requesterId) { return requesterId == requester.id }), 1);	// char vs int comparison
			// day passess count is not updated. (Will be handled when agents login)
			!requester.license.occasional && _this.updateAvailableLicenseCount(requester.license, -1);
		});

		// resetting the previous selected license for remaining requesters who are removed.
		mappingIds.forEach(function(requesterId) { _this.requesterLicenseMapping[requesterId] = undefined });
	},
	businessFunctionFieldInit: function(selectedWorkspace) {
		if(selectedWorkspace.template_type === 'blank_template') {
			var _this = this;
			var businessFunction = this.workspaceSwitcherData.businessFunction;
			var options = [];
			var placeHolder = I18n.t("js_translations.select");
			for(var id in this.workspaceSwitcherData.businessFunction) {
				options.push({ id: id, text: businessFunction[id] });
			}
			jQuery('#ws-business-function').select2({
				data: options,
				placeholder: placeHolder,
				minimumResultsForSearch: -1
			}).on('change', function(e){
				jQuery('.ws-ticket-type-field:not(.ws-ticket-types)')[e.val === 'it' ? 'hide' : 'show']();
				jQuery('.ws-ticket-type-field.ws-ticket-types')[e.val === 'it' ? 'show' : 'hide']();
				jQuery('.it-function').toggleClass('hide', e.val != 'it');
				jQuery('.business-function').toggleClass('hide', e.val === 'it');
				_this.handleRequesterLicenseAddition(e.val, selectedWorkspace);
			});
		}
	},
	getAddedRequestersWithLicense: function() {
		var requestersWithLicense = {};
		requestersWithLicense = this.selectedRequestersAsAdmins.reduce(function(requesters, user) {
			requesters[user.id] = { name: user.license.name, occasional: user.license.occasional };
			return requesters;
		}, {});
		return requestersWithLicense;
	},
	isNewWSGuideNotShown: function() {
		return typeof this.wsAccountData.wsPreferences.isNewWSPopupShown == 'number';
	},
	setWorkspacePopupInteractionData: function(interactionData) {
		privateApiAjax({
			url: API_V2_PATH+'/users/'+this.wsAccountData.current_user_id+'/workspace_banner',
			type: 'PUT',
			dataType: 'json',
			data: ItilUtil.jsonStringifyWrapper({
				banner_defaults: interactionData
			})			
		});
		Object.assign(this.wsAccountData.wsPreferences, interactionData);
	},

	getPopupData: function(popupList, placeholder) {
		var _this = this;
		var popupData = popupList.map(function(popupName, index){
			return {
				name: popupName,
				next: popupList[index+1],
				title: _this.getPopupTitle(popupName, placeholder),
				description: I18n.t('js_translations.workspace.guide_info.'+popupName+'.description'),
				workspaceId: _this.wsAccountData.wsPreferences.isNewWSPopupShown
			};
		});
		return popupData;

	},
	guideWorkspace: function(canAutoOpenSwitcher, interactionData) {

		// While switching from ember route to admin route, this function is called, which is not required for MSP
		if(this.isMSP) {
			return;
		}

		// when second workspace is created and global admin visits admin page, auto open sidepane to educate global settings and primary workspace
        // should not auto open when redirected via "recommended for you" page, i.e. when inline manual topic is active
		var isAdminPage = window.location.href.includes('admin/home') && !window.location.href.includes('?topic'),
		_this = this,
		showGlobalSettingsBtnPopup = interactionData.isGlobalSettingsBtnPopupShown == false,
		showPrimaryWSPopup = interactionData.isPrimaryWSPopupShown == false;
		// return here during initial page load if user opens side pane before api finished
		if(this.totalWorkspaces == 0) {
			return;
		}
		
		/** 
		 * For the workspace switcher to render it is dependent on 2 meta datas which are fetched via 2 API invocations
		 * - /workspaces/meta
		 * - /users/<user_id>/workspaces
		 * We invoke the above 2 apis only on opening the swithcer, meaning before the guideWorkspace method executes we need to have these meta data for the guide popups to work.
		 * Hence we return from execution of the meta data is not available and this method is again invoked from getWorkspacesData() method in the success callback
		 */
		if(_this.shouldGetUpdatedWSData || _this.shouldGetUpdatedTemplateData) {
			_this.getUpdatedTempatesAndWSData.call(_this);
			return;
		}

		if(!interactionData.isFirstVisitDone) {
			isAdminPage && this.openSwitcher(canAutoOpenSwitcher);
			if(this.$switcherBtn.hasClass('selected')) {
				if(this.isTrialAccount && this.isWSPlayGod) {
          // the delay is to ensure the switcher is completely expanded from left to right.
					setTimeout(this.showWorkspaceIntro.bind(this), 400);
				}
				this.setWorkspacePopupInteractionData({ isFirstVisitDone: true });
			}
		} else if(showGlobalSettingsBtnPopup || showPrimaryWSPopup || this.isNewWSGuideNotShown()) {
			isAdminPage && this.openSwitcher(canAutoOpenSwitcher);
			setTimeout(function() {
				if(_this.$switcherBtn.hasClass('selected')) {
					var isGlobalSettingsExist = _this.$workspaceSwitcherContent.find('.gs-btn-container:not(.hide)').length;
					var isPrimaryWSExist = _this.$workspaceSwitcherContent.find('.active-workspaces > a.primary-ws').length;
					var $newWorkspace = _this.$workspaceSwitcherContent.find('.active-workspaces > a[data-id='+_this.wsAccountData.wsPreferences.isNewWSPopupShown+']');
					var isNewWSExist = $newWorkspace.length;
					var popupList = [];
					if(isNewWSExist && _this.isNewWSGuideNotShown()) {
						popupList.push('new_workspace');
					}
					if(isPrimaryWSExist && showPrimaryWSPopup) {
						popupList.push('primary_workspace');
					}
					if(isGlobalSettingsExist && showGlobalSettingsBtnPopup) {
						popupList.push('global_settings');
					}
					_this.getAppMainContainer().append(HBSUtils.getTemplate('workspace/feature_guide')({popupList: _this.getPopupData(popupList, $newWorkspace)}))
					popupList.forEach(function(popupName){
						_this.setPopupGuide(popupName, popupName);
					});
					jQuery('#'+popupList[0]).show();
					_this.setPopupGuide(popupList[0]); //need to hit api to complete first shown popup
				}
			}, 400);
		}
	},
	getPopupTitle: function(popupName, $newWorkspace) {
		if(popupName == 'your_workspace') {
			return I18n.t('js_translations.workspace.guide_info.ws_migrate_switcher.your_workspace');
		} else if (popupName == 'business_team') {
			return I18n.t('js_translations.workspace.guide_info.ws_migrate_switcher.business_team');
		} else if ( popupName == 'manage_workspace') {
			return I18n.t('js_translations.workspace.guide_info.ws_migrate_switcher.manage_workspace');
		}else if ( popupName == 'learn_more_ws') {
			return I18n.t('js_translations.workspace.guide_info.ws_migrate_switcher.learn_more_ws');
		}else if(popupName == 'new_workspace') {
			return  I18n.t('js_translations.workspace.guide_info.new_workspace.title', { workspace_name: $newWorkspace.find('.ws-name').text() })
		} else if(popupName == 'primary_workspace') {
			return I18n.t('js_translations.workspace.primary_workspaces');
		} else {
			return I18n.t('js_translations.workspace.global_settings.title');
		}
	},
	getAppMainContainer: function() {
		return jQuery('#body-container').is(':visible') ? jQuery('#body-container') : jQuery('#ember-body-content');
	},
	getWSSwitcherInfo: function() {
		var title, description;
		if(this.isWSPlayGod) {
			title = I18n.t('js_translations.workspace.guide_info.ws_switcher_btn.title_1');
			description = I18n.t('js_translations.workspace.guide_info.ws_switcher_btn.description.info_1');
		} else if(this.wsAccountData.is_multi_workspace_mode && this.totalWorkspaces >= 1 && this.wsAccountData.has_global_settings_access) {
			title = I18n.t('js_translations.workspace.guide_info.ws_switcher_btn.title_2');
			description =  I18n.t('js_translations.workspace.guide_info.ws_switcher_btn.description.info_2');
		} else {
			title = I18n.t('js_translations.workspace.guide_info.ws_switcher_btn.title_3')
			description =  I18n.t('js_translations.workspace.guide_info.ws_switcher_btn.description.info_3');
		}
		return {
			name: 'ws_switcher_btn',
			title:  title,
			description: description
		};
	},
	showManageWsPopup: function() {
		if(!this.$switcherBtn.hasClass('selected') && !this.wsAccountData.wsPreferences.isSwitcherBtnPopupShown) {
			jQuery('body').append(HBSUtils.getTemplate('workspace/feature_guide')({popupList: [ this.getWSSwitcherInfo() ]}));
			this.positionWorkspaceBtnInfo(jQuery('#ws_switcher_btn'));
			this.setWorkspacePopupInteractionData({ isSwitcherBtnPopupShown: true });
		}
	},

	getBusinessTeamSlider: function(popupId, targetElementId) {
		jQuery('#switcher-menu-options').addClass('with-popup');
		jQuery('.collapsed  #expand-collapse-btn').click();
		this.setPopupGuide(popupId, targetElementId);
	},

	getManageWsSwitcher: function(popupId, targetElementId) {
		jQuery('#switcher-menu-btn').click();
		jQuery('#switcher-menu-options').addClass('with-popup');
		this.setPopupGuide(popupId, targetElementId);
	},

	getLearnMorePopup: function(isFirstPopup) {
		var _this = this;
		_this.openSwitcher(isFirstPopup);
		setTimeout(function() {
			jQuery('#switcher-menu-btn').click();
			jQuery('#switcher-menu-options').addClass('with-popup');
			_this.getAppMainContainer().append(HBSUtils.getTemplate('workspace/learn_more_ws_popup')({popupCount: _this.wsMigrationPopupCount}));
			_this.positionLearnMoreWsInfo(jQuery('.learn_more_ws'));
			jQuery('.learn_more_ws').show();
		}, 400);
	},

  showWorkspaceIntro: function () {
    var $primaryWorkspace;
    var _this = this;
    var $switcherIntroduction = jQuery('#switcher-introduction');
    var elementPosition, infoPosition;
		var $currentPage = $switcherIntroduction.find('#current-page');
		var $introPrevPageBtn = $switcherIntroduction.find('#previous-info');
		var $introNextPageBtn = $switcherIntroduction.find('#next-info');

    var showPopup = function () {
      _this.$workspaceSwitcherContent.find('#switcher-menu-btn').removeClass('active-btn');
      if(_this.$switcherBtn.hasClass('selected')
        && !$switcherIntroduction.is(':visible')
      ) {
          _this.$switcherMenuOptionsContainer.hide();
          if($currentPage.text() != '1') {
              $switcherIntroduction.find('.intro-body').addClass('hide');
              $switcherIntroduction.find('.intro-body.section-1').removeClass('hide');
              $currentPage.text('1');
              $introPrevPageBtn.removeClass('active');
              $introNextPageBtn.addClass('active');
          }
          $primaryWorkspace = _this.$workspaceSwitcherContent.find('.active-workspaces > a');
		  // Scroll primary workspace into view
		  _this.$workspaceSwitcherContent[0].scrollTop = 0;
          elementPosition = $primaryWorkspace.offset();
          infoPosition = { top: elementPosition.top - 13, left: ItilUtil.isRTL ? elementPosition.left - introPopupWidth - 34 : elementPosition.left + $primaryWorkspace[0].offsetWidth + 34 };
          $switcherIntroduction.css(infoPosition).show();
          _this.$body.addClass('switcher-info-open');
          _this.$body.append('<div id="ws-switcher-backdrop" class="modal-backdrop fade in workspace-contents"></div>');
      }
    }

    var ANCHOR_SELECTOR = '.active-workspaces > a';
    if (jQuery(_this.$workspaceSwitcherContent).find(ANCHOR_SELECTOR).length) { // Check if anchor element is already present
      showPopup();
    } else { // Wait for anchor element to be present
      var observer = new MutationObserver(function (mutations, instance) {
        var element = jQuery(_this.$workspaceSwitcherContent).find(ANCHOR_SELECTOR);
        if (element.length) {
          showPopup();
          instance.disconnect();
        }
      });
      observer.observe(_this.$workspaceSwitcherContent.get()[0], { childList: true, subtree: true });
    }
  },

	openSwitcher: function(canAutoOpenSwitcher) {
		if(!this.$switcherBtn.hasClass('selected')) {
			canAutoOpenSwitcher && this.$switcherBtn.trigger('click', 'PROGMATIC_CHANGE');
		}
	},
	triggerSliderMethod: function(popupId, isFirstPopup) {
		var _this = this;
		var targetElementId = popupId;
		switch(popupId) {
			case 'your_workspace': {
				_this.openSwitcher(isFirstPopup);
				setTimeout(function() {
					_this.setPopupGuide(popupId, targetElementId);
				}, 400);
				break;
			}
			case 'business_team': {
					if (_this.$switcherBtn.hasClass('selected')) {
						_this.getBusinessTeamSlider(popupId, targetElementId);		
					} else {
						_this.openSwitcher(isFirstPopup);
						setTimeout(function() {
							_this.getBusinessTeamSlider(popupId, targetElementId);
						}, 400);
					}
				break;
			}
			case 'learn_more_ws':
			case 'manage_workspace': {
				if (_this.$switcherBtn.hasClass('selected')) {
					_this.getManageWsSwitcher(popupId, targetElementId);
				} else {
					_this.openSwitcher(isFirstPopup);
					setTimeout(function() {
						_this.getManageWsSwitcher(popupId, targetElementId);
					}, 400);
				}			
				break;
			}
		}
	},

	setPopupGuide: function(popupId, targetElementId) {
		var $targetElement = targetElementId && jQuery('#'+targetElementId);
		switch(popupId) {
			case 'global_settings': {
				if(targetElementId) {
					this.positionGlobalSettingsInfo($targetElement);
				} else {
					this.setWorkspacePopupInteractionData({ isGlobalSettingsBtnPopupShown: true });
				}
				break;
			}
			case 'primary_workspace': {
				if(targetElementId) {
					this.positionPrimaryWorkspaceInfo($targetElement);
				} else {
					this.setWorkspacePopupInteractionData({ isPrimaryWSPopupShown: true });
				}
				break;
			}
			case 'new_workspace': {
				if(targetElementId) {
					this.positionNewWorkspaceInfo($targetElement, this.wsAccountData.wsPreferences.isNewWSPopupShown, false);
				} else {
					this.setWorkspacePopupInteractionData({ isNewWSPopupShown: true });
				}
				break;
			}
			case 'ws_switcher_btn': {
				if(targetElementId) {
					this.positionWorkspaceBtnInfo($targetElement);
				} else {
					this.setWorkspacePopupInteractionData({ isSwitcherBtnPopupShown: true });
				}
				break;
			}
			case 'your_workspace': {
				if(targetElementId) {			
					this.positionMigrateWorkspaceInfo($targetElement);
				} else {
					this.setWorkspacePopupInteractionData({ isYourWSPopupShown: true });
				}
				break;
			}
			case 'business_team': {
				if(targetElementId) {
					this.positionBusinessTeamInfo($targetElement);
				} else {
					this.setWorkspacePopupInteractionData({ isOnboardingInfoPopupShown: true });
				}
				break;
			}
			case 'manage_workspace': {
				if(targetElementId) {
					this.positionManageWorkspaceInfo($targetElement);
				} else {
					this.setWorkspacePopupInteractionData({ isManageWorkspaceShown: true });
				}
				break;
			}
		}
	},
	positionGlobalSettingsInfo: function($globalSettingsInfo) {
		var $globalSettingsCta = this.$workspaceSwitcherContent.find('#global-settings-btn');
		this.positionWSNudgeInfo($globalSettingsCta, $globalSettingsInfo);
	},
	positionPrimaryWorkspaceInfo: function($primaryWorkspaceInfo) {
		var $primaryWorkspace = this.$workspaceSwitcherContent.find('.active-workspaces > a.primary-ws');
		this.positionWSNudgeInfo($primaryWorkspace, $primaryWorkspaceInfo);
	},
	positionNewWorkspaceInfo: function($newWorkspaceInfo, wsId, isScrollEvent) {
		var $newWorkspace = this.$workspaceSwitcherContent.find('.active-workspaces > a[data-id='+wsId+']');
		!isScrollEvent && $newWorkspace[0].scrollIntoView();
		this.positionWSNudgeInfo($newWorkspace, $newWorkspaceInfo);
	},
	positionWorkspaceBtnInfo: function($workspaceBtnInfo) {
		elementPosition = this.$switcherBtn.offset() || { top: 0, left: 0 };// a error scenario fallback, ideally should not happen
		infoPosition = { top: elementPosition.top + this.$switcherBtn[0].offsetHeight + 19, left: ItilUtil.isRTL ? elementPosition.left - switcherBtnPopupWidth : elementPosition.left };
		$workspaceBtnInfo.css(infoPosition).show();
	},
	positionMigrateWorkspaceInfo: function($workspaceBtnInfo) {
		var $elementTarget = jQuery('#created-workspaces .active-workspaces > a[data-id="2"]');
		this.positionWSNudgeInfo($elementTarget, $workspaceBtnInfo);
	},

	positionBusinessTeamInfo: function($workspaceBtnInfo) {
		var $busnessTeamSlider = jQuery('.explore-workspaces .explore-ws-header #expand-collapse-btn');
		this.positionWSNudgeInfo($busnessTeamSlider, $workspaceBtnInfo);
	},

	positionManageWorkspaceInfo: function($workspaceBtnInfo) {
		var $manageWS = jQuery('#switcher-menu-options .manage-ws-container');
		this.positionWSNudgeInfo($manageWS, $workspaceBtnInfo);
	},

	positionLearnMoreWsInfo: function($workspaceBtnInfo) {
		var $learnMoreWS = jQuery('#switcher-menu-options #workspace-intro-link');
		this.positionWSNudgeInfo($learnMoreWS, $workspaceBtnInfo);
	},

	positionWSNudgeInfo: function($elementTarget, $infoTarget) {
		elementPosition = $elementTarget.offset() || { top: 0, left: 0 };// a error scenario fallback, ideally should not happen
		infoPosition = { top: elementPosition.top + ($elementTarget[0].offsetHeight / 2) - 18, left: ItilUtil.isRTL ? ((elementPosition.left - nudgePopupWidth) + 10) : (elementPosition.left + $elementTarget[0].offsetWidth + 20) };
		$infoTarget.css(infoPosition);
	},

	getWorkspaceTemplate: function(templateType) {
		return this.allTemplates.find(function(ws){ return ws.template_type === templateType });
	},

	positionFeedbackForm: function(eleSelector, fromWsSwitcher) {
		var element = jQuery(eleSelector);
		var elementOffset = element.offset();
		var containerOffset = jQuery('#workspace-switcher-content').offset();
		var position;
		if (fromWsSwitcher) {
			position = { top: elementOffset.top - containerOffset.top + 16, left: ItilUtil.isRTL ? (elementOffset.left - feedbackContainerWidth - 1) : (elementOffset.left - containerOffset.left + element[0].offsetWidth + 1) };
		} else {
			position = { top: elementOffset.top - containerOffset.top + element[0].offsetHeight + 1, left: ItilUtil.isRTL ? elementOffset.left - containerOffset.left : (elementOffset.left - containerOffset.left - feedbackContainerWidth + element[0].offsetWidth + 5) };
		}
		this.feedbackForm.show();
		this.feedbackContainer.css(position);
	},

	hideFeedback() {
		this.feedbackForm.hide();
		jQuery('#feedback-modal-backdrop').remove();
	},

	toggleFeedbackSend() {
		var disableSubmit = !jQuery("#ws-feedback-msg").val().trim();
		jQuery("#feedback-submit").toggleClass("disabled", disableSubmit).attr('disabled', disableSubmit);
	},

	getFeedbackContainer() {
		this.feedbackMsg.val('');
		this.toggleFeedbackSend();
		this.feedbackContainer.show();
	},

	getExploreWSTemplateViewState: function() {
		var exploreWSState = localStorage.getItem('isExploreWSTemplateExpanded');
		return exploreWSState === null ? this.wsAccountData.is_multi_workspace_mode : exploreWSState === 'false';
	},

	/**
	 * This methods loaded the following data
	 * - current user workspaces data
	 * - workspaces meta data
	 * The above 2 are required for the loading the switcher
	 * Note: while calling the method, bind the `this` context
	 */
	getUpdatedTempatesAndWSData: function() {
		if(this.shouldGetUpdatedWSData) {
			this.getWorkspacesData();
			this.shouldGetUpdatedWSData = false;
		}
		if(this.shouldGetUpdatedTemplateData) {
			this.getTemplatesData();
			this.shouldGetUpdatedTemplateData = false;
		}
	},

 

	/**
	 * This method adds the functional binding for the DOM based events and interactions
	 */
	bindEvents: function() {
		jQuery(document).off(".workspace_switcher");
		var $primaryWorkspaceTag, elementPosition, infoPosition;
		var $switcherIntroduction = jQuery('#switcher-introduction');
		var _this = this;
		var $primaryWorkspaceInfoContainer;
		var $currentPage = $switcherIntroduction.find('#current-page');
		var $introPrevPageBtn = $switcherIntroduction.find('#previous-info');
		var $introNextPageBtn = $switcherIntroduction.find('#next-info');
		const $searchBar = _this.$searchWorkspacesContainer.find('#ws-switcher-searchbar');

		// WS loacal searchbar logic
		var filterResultsOnDOM = function() {
			var showCounter = 0; // No. of items currently shown. 
			var query = jQuery('#ws-switcher-searchbar').val().toLowerCase();

			_this.$createdWorkspacesContainer.find('.workspace-switcher-btn').each(function(i, element) {
				var matchFound = jQuery(element).attr('data-name').toLowerCase().includes(query);
				matchFound && showCounter++;
				toggleShowHide($(this), matchFound);
			});

			_this.handleEmptyState(showCounter === 0, query.length > 0);

		}
		
		var onSearchBarInput = function() {

			// When server search is enabled, results will be filtered on the server side
			if ( _this.serverSearchEnabled ) {
				var query = $searchBar.val().toLowerCase();
				_this.query = query;
				_this.resetAndLoadActiveWorkspaces();
			} else {
				filterResultsOnDOM();
				_this.adjustActionContentWidth();
			}
		}

		_this.handleEmptyState = function(isEmpty, hasQuery) {
			
			var $emptyState = _this.$createdWorkspacesContainer.find('#ws-list-empty');
			
			if (isEmpty) {
				jQuery('#ws-list-empty p').html(I18n.t('js_translations.admin_search_no_results_new_short', {query: $searchBar.val()}));
				$emptyState.css( "display", "flex" );
			} else {
				$emptyState.hide();
			}

			// If no elements is shown, show the empty state
			toggleShowHide(_this.$searchWorkspacesContainer.find('> .clear-input'), hasQuery);
		};

		jQuery(document).on('input', '#ws-switcher-searchbar', _.debounce(onSearchBarInput, 200));

		// Clear input logic - run search with empty string, update input box with empty string
		jQuery(document).on('click', '.ws-switcher-search-container > .clear-input', function () {
			$searchBar.val('');
			$searchBar.trigger('input')
		})


		// Don't debounce the scroll, as the seach bar should be updated in real time
		jQuery('#workspace-switcher-content').on('scroll', function(){

			let global_settings = _this.$workspaceSwitcherContent.find('.gs-btn-container');
			let global_settings_height = global_settings[0]? global_settings[0].offsetHeight : 0;
			let action_content = _this.$workspaceSwitcherContent.find('.action-contents');
			let action_content_height = action_content[0].offsetHeight;

			if(_this.$workspaceSwitcherContent[0].scrollTop > global_settings_height) {
				action_content.addClass('docked');
				_this.$createdWorkspacesContainer.css( "margin-top", action_content_height + 'px' );
			} else {
				action_content.removeClass('docked');
				_this.$createdWorkspacesContainer.css( "margin-top", '' );
			}
		});

		jQuery(document).on('click.workspace_switcher', '#workspace-switcher-menu button.nav-trigger', function(event, param){
			setTimeout(function(){
				jQuery('#workspace-switcher-content').scrollTop(0);
				ItilUtil.handleEllipsis(_this.$createdWorkspacesContainer);
			},100);

			if (_this.isMSP) {
				_this.getWorkspacesData();
			} else {
				_this.getUpdatedTempatesAndWSData.call(_this);
				if(!param) {
					setTimeout(function(){ _this.guideWorkspace(false, _this.wsAccountData.wsPreferences); },100);
				}
			}
		});

		jQuery(document).on('click', '.ws-favourite > button', function(event){
			// stop the event from bubbling up
			event.stopPropagation();
			event.preventDefault();

			var url = jQuery(this).attr("actionURL");
			jQuery('.twipsy').remove();
			_this.$createdWorkspacesContainer.addClass('re-loading');

			// "_this" refers to the workspace switcher object, which is initialized outside of this function. Be careful if you think to initialize it here.
			privateApiAjax({
				url: API_V2_PATH+'/users/'+_this.wsAccountData.current_user_id+url,
				type: "PUT",
				success: function() {
					_this.$createdWorkspacesContainer.removeClass('re-loading');
					// For local search, filter results on the DOM.
					let onLoadCB = _this.serverSearchEnabled ? null : filterResultsOnDOM;
					// Reset to move the favourite workspace to the top or unfavourite workspace to the respective position
					_this.resetAndLoadActiveWorkspaces(onLoadCB);
				},
				error: function () {
					_this.$createdWorkspacesContainer.removeClass('re-loading');
					ItilUtil.showToastr(I18n.t("js_translations.common.something_went_wrong"), "error");
				}
			});
		});

		// Below events are not applicable for MSP. Hence, return.
		if(_this.isMSP) {
			return;
		}

		jQuery(document).on('mouseover.workspace_switcher', '.ws-primary, #ws-primary-info-container', function() {
			$primaryWorkspaceTag = jQuery('.ws-primary').closest('a');
			elementPosition = $primaryWorkspaceTag.offset();
			infoPosition = { top: elementPosition.top, left: ItilUtil.isRTL ? (elementPosition.left - primarWSInfoPopupWidth) + 15 : elementPosition.left + $primaryWorkspaceTag[0].offsetWidth - 14 };
			$primaryWorkspaceInfoContainer = jQuery('#ws-primary-info-container');
			if(!$primaryWorkspaceInfoContainer.length) {
				_this.$body.append(HBSUtils.getTemplate('workspace/primary_workspace_info')())
				$primaryWorkspaceInfoContainer = jQuery('#ws-primary-info-container');
			}
			$primaryWorkspaceInfoContainer.css(infoPosition).show();
		}).on('mouseleave.workspace_switcher', '.ws-primary, #ws-primary-info-container', function(){
			$primaryWorkspaceInfoContainer.hide();
		});

		jQuery(document).on('click', '#learn-more-done-button', function() {
			_this.setWorkspacePopupInteractionData({ isLearnMoreWsShown: true });
			jQuery('.learn_more_ws').hide();
		});

		jQuery(document).on('click.workspace_switcher', '#switcher-menu-btn', function (event) {
			_this.positionSwitcherMenu(_this.$switcherMenuOptionsContainer.is(':visible'), event.type);
		});

		jQuery('#workspace-switcher-content').on('scroll', function (event) {
			_this.positionSwitcherMenu(_this.$switcherMenuOptionsContainer.is(':visible'), event.type);
		});

		jQuery(document).on('click', '#wm-send-feedback-link', function() {
			_this.positionFeedbackForm(this);
			_this.getFeedbackContainer();	
			_this.feedbackContainer.addClass('manage-class');
		});

		jQuery(document).on('click.workspace_switcher', '#send-feedback-link', function() {
			_this.positionFeedbackForm('#workspace-switcher-content .action-contents', true);
			_this.$body.append('<div class="modal-backdrop fade in" id="feedback-modal-backdrop"></div>');
			_this.$switcherMenuOptionsContainer.hide();
			_this.getFeedbackContainer();
		});

		jQuery(document).on('click', '#feedback-cancel', function() {
			_this.hideFeedback();			
		});
		jQuery(document).on('input propertychange', '#ws-feedback-msg', _this.toggleFeedbackSend);

		jQuery(document).on('click', '#feedback-submit', '.manage-class #feedback-submit', function() {
			var $wsFBMsg = jQuery("#ws-feedback-msg"),
			$wsFBSentBox = jQuery("#feedback-sent");
			jQuery.ajax({
				type: "POST",
				url: "/feedback",
				data: {
					"feedback_msg": $wsFBMsg.val().trim(),
					"feedback_subject": "[Workspace feedback]: ",
					"feedback_mail_type": 'Workspace feedback'
				},
				success: function (response) {
					_this.hideFeedback();
					$wsFBSentBox.addClass('flex');
					setTimeout(function () { $wsFBSentBox.removeClass('flex') }, 2000);
				},
				error: function (response) {
					_this.hideFeedback();
					ItilUtil.showToastr(I18n.t("js_translations.common.something_went_wrong"), "error");
				}
			});
    });

		var $createdWorkspaceBtn,
		$maxWorkspaceInfoContainer,
		wsCountInfomsg;
		jQuery(document).on('mouseover', '#create-new-workspace.create-btn-disabled', function() {
			$createdWorkspaceBtn = jQuery(this);
			elementPosition = $createdWorkspaceBtn.offset();
			infoPosition = { top: elementPosition.top, left: ItilUtil.isRTL ? (elementPosition.left - (createBtnDisabledInfoWidth + 15)) : (elementPosition.left + $createdWorkspaceBtn[0].clientWidth + 16) };
			$maxWorkspaceInfoContainer = jQuery('#ws-count-info');
			if(!$maxWorkspaceInfoContainer.length) {
				if(_this.disableWSCreateSb){
					wsCountInfomsg = I18n.t("js_translations.workspace.sandbox.prod_create");
				}
				else if(_this.wsAccountData.is_sandbox_account){
					wsCountInfomsg = I18n.t("js_translations.workspace.sandbox.sb_create");
				}
				else{
					wsCountInfomsg = I18n.t("js_translations.workspace.ws_count_info", {wsLimit: _this.maxWorkspacesLimit});
				}
				jQuery('<div id="ws-count-info">' + wsCountInfomsg + '</div>').prependTo('body');
				$maxWorkspaceInfoContainer = jQuery('#ws-count-info');
			}
			if(_this.totalWorkspaces >= _this.maxWorkspacesLimit || (_this.disableWSCreateSb) || _this.wsAccountData.is_sandbox_account){
				$maxWorkspaceInfoContainer.css(infoPosition).show();
			}
		}).on('mouseleave', '#create-new-workspace.create-btn-disabled', function(){
			$maxWorkspaceInfoContainer.hide();
		});

		jQuery(document).on('mousedown.workspace_switcher', function(e) {
			var $target = jQuery(e.target),
			$learnMoreWsIframe = jQuery('.learn_more_ws #workspace_ifr');
			if(jQuery('#workspace_ifr:visible').length) {
				$learnMoreWsIframe.length && $learnMoreWsIframe.attr('src', $learnMoreWsIframe.attr('src'));
			}
			if(!$target.closest('.workspace-contents').length) {
				_this.removeSwitcherIntro();
				jQuery('.feature-info-container').hide();
				if(window.location.href.includes('admin/home') && jQuery('#post-migration-modal').css('display') !== 'block') {
					setTimeout(function() {
						_this.showManageWsPopup();
					}, 400);
				}
			} else if($target.attr('id') == 'close-switcher-intro') {
				_this.removeSwitcherIntro();
			}
			if(!jQuery(e.target).is('#switcher-menu-btn') && !$target.closest('#switcher-menu-options').length) {
				_this.$switcherMenuOptionsContainer.hide();
				_this.$workspaceSwitcherContent.find('#switcher-menu-btn').removeClass('active-btn');
			}
		});

		var isPreviousArrowClicked, currentPageNumber, pageLimit, pageToView;
		$switcherIntroduction.find('#previous-info, #next-info').click(function(e){
			isPreviousArrowClicked = e.target.id == 'previous-info';
			currentPageNumber = Number($currentPage.text());
			pageLimit = isPreviousArrowClicked ? currentPageNumber > 1 : currentPageNumber < 5;
			if(pageLimit) {
				pageToView = isPreviousArrowClicked ? currentPageNumber - 1 : currentPageNumber + 1;
				$switcherIntroduction.find('.section-'+pageToView).removeClass('hide').siblings('.intro-body').addClass('hide');
				$currentPage.text(pageToView);
				if(pageToView == 1) {
					$introNextPageBtn.addClass('active');
					$introPrevPageBtn.removeClass('active');
				} else if(pageToView == 5) {
					$introPrevPageBtn.addClass('active');
					$introNextPageBtn.removeClass('active');
				} else {
					$introNextPageBtn.addClass('active');
					$introPrevPageBtn.addClass('active');
				}
			}
		});

		jQuery(document).on('click.workspace_switcher', '#create-new-workspace:not(.create-btn-disabled)', function() {
			if(_this.shouldGetUpdatedTemplateData) {
				_this.getTemplatesData();
				_this.shouldGetUpdatedTemplateData = false;
			}
			hideActiveMenu() // hide workspace switcher - method exist in public/javascripts/utils.js
			_this.$switcherMenuOptionsContainer.hide();
			_this.$createWorkspaceModal.find('.workspace-preview, .workspace-create, .workspace-loader').remove();
			_this.$createWorkspaceModal.find('.workspace-templates').removeClass('hide');
			jQuery('#create-workspace-modal-content').removeClass('ws-with-footer');
			_this.removeSwitcherIntro();
			jQuery('#ws-create').click();
		});

		var $wsCreateButton, buttonData, $createWorkspaceModalContent, selectedWorkspace, $blankWorkspace, isBlankWorkspaceBtnContent, workspaceDetails;
		jQuery(document).on('click.workspace_switcher','.ws-template-container, .ws-template-container-flag, .blank-workspace, .continue-with-template, .blank-workspace-flag', function(e){
			$blankWorkspace = _this.$createWorkspaceModal.find('.blank-workspace');
			isBlankWorkspaceBtnContent = $blankWorkspace.has(e.target).length;
			if(e.target.nodeName == 'BUTTON' || isBlankWorkspaceBtnContent) {
				$wsCreateButton = isBlankWorkspaceBtnContent ? $blankWorkspace : jQuery(e.target);
				buttonData = $wsCreateButton.data();
				$createWorkspaceModalContent = jQuery('#create-workspace-modal-content');
				selectedWorkspace = _this.allTemplates.find(function(ws){ return ws.template_type === buttonData.templateType });
				jQuery.extend(selectedWorkspace, {isSandbox: _this.wsAccountData.is_sandbox_account});
				if($wsCreateButton.hasClass('continue-with-template')) {
					_this.$createWorkspaceModal.find('.workspace-preview').remove();
				} else {
					_this.$createWorkspaceModal.find('.workspace-templates').addClass('hide');
				}
				$createWorkspaceModalContent.addClass('ws-with-footer');
				workspaceDetails = selectedWorkspace || _this.blankWorkspace;
				jQuery.extend(workspaceDetails, {
					accountAdmins: _this.workspaceSwitcherData.accountAdmins, isBusinessAgentLicenseInAccount: _this.workspaceSwitcherData.businessAgentAddon,
					ticketTypes: window.srTypes, ticketTypesPrefixMap: window.ticketTypesPrefixMap, itWorkspaceIncTypes: window.itWorkspaceIncTypes,
					hiddenAdminCount: Object.keys(_this.workspaceSwitcherData.accountAdmins || {}).length - 3,
					isITtemplate: (workspaceDetails.template_type == 'it'),
					isProOrEnterprise: isProPlan || isEnterprisePlan,
					isEsmCloudType: _this.wsAccountData.is_esm_cloud_type,
				});

				_this.$createWorkspaceModal.append(HBSUtils.getTemplate('workspace/'+buttonData.type)(workspaceDetails));
				if(buttonData.type =='preview'){
					_this.$createWorkspaceModal.find('.workspace-preview .workspace-details .ws-header .ws-it-function').toggleClass('hide', selectedWorkspace && selectedWorkspace.template_type != 'it');
					_this.$createWorkspaceModal.find('.workspace-preview .workspace-details .ws-header .ws-business-function').toggleClass('hide', selectedWorkspace && selectedWorkspace.template_type == 'it');
				}
				if(buttonData.type !='preview') {
					jQuery('#create-workspace-modal').find('#create-modal-title .draft-tag').remove();
					jQuery('#create-workspace-modal').find('#create-modal-title h2').after('<div id="title-draft-tag" class="draft-tag">' + I18n.t('js_translations.workspace.in_setup') + '</div>');
				}
				$createWorkspaceModalContent.scrollTop(0);
				if(buttonData.type == 'create') {
					jQuery('#sample-ws-data').itoggle();
					if (_this.totalWorkspaces >= _this.createLimitBannerCount) {
						jQuery('#create-workspace-modal').find('#create-modal-title .progress-bar-container').remove();
						var isShrinked = localStorage.getItem('workspaceProgressBarCollapsed');
						var percentage = (_this.totalWorkspaces / _this.maxWorkspacesLimit) * 100;
						jQuery("#title-draft-tag").after(HBSUtils.getTemplate("workspace/progress-bar")({
							isShrinked: isShrinked,
							total_workspace: _this.totalWorkspaces,
							percentage: `--progress-value:${percentage}`,
							banner_text: I18n.t("js_translations.workspace.utilized_workspace", { total_ws: _this.maxWorkspacesLimit }),
						}));
					}
					_this.businessFunctionFieldInit(workspaceDetails);
					_this.workspaceAdminsFieldInit(workspaceDetails);
				} else if(selectedWorkspace){
					jQuery('button.create-template-workspace').data(selectedWorkspace);
					ItilUtil.handleEllipsis('#ws-tabs');
				}
			}
		});

		jQuery(document).on('mouseover.workspace_switcher', '.progress-bar-container #progress-circle', _.debounce(function () {
			if (localStorage.getItem('workspaceProgressBarCollapsed')) {
				var $progressBarContainer = jQuery('#create-workspace-modal').find('#create-modal-title .progress-bar-container');
				$progressBarContainer.addClass("active");
				if (!$progressBarContainer.find(".banner-content").length) {
					$progressBarContainer.append('<span class="banner-content">' + I18n.t("js_translations.workspace.utilized_workspace", { total_ws: _this.maxWorkspacesLimit }) + '</span>');
				}
			}
		}, 200)).on('mouseout.workspace_switcher', '.progress-bar-container #progress-circle', _.debounce(function () {
			if (localStorage.getItem('workspaceProgressBarCollapsed')) {
				var $progressBarContainer = jQuery('#create-workspace-modal').find('#create-modal-title .progress-bar-container');
				$progressBarContainer.find(".banner-content").remove();
				$progressBarContainer.removeClass("active");
			}
		},200));

		jQuery(document).on('click.workspace_switcher', '.progress-bar-container .shrink-button', function () {
			localStorage.setItem('workspaceProgressBarCollapsed', true);
			var $progressBarContainer = jQuery('#create-workspace-modal').find('#create-modal-title .progress-bar-container');
			$progressBarContainer.find(".banner-content, .shrink-button").hide();
			$progressBarContainer.removeClass("active");
			jQuery("#progress-circle").show();
		});


		var $selectedTab;
		jQuery(document).on('click.workspace_switcher', '#ws-tabs .tab-info', function(){
			jQuery('#ws-tabs .tab.active-new-border').removeClass('active-new-border');
			$selectedTab = jQuery(this).parent();
			$selectedTab.addClass('active-new-border');
			jQuery('.preview-image.active').removeClass('active');
			jQuery('#'+$selectedTab.attr('id')+'-preview').addClass('active');
		});

		jQuery(document).on('click.workspace_switcher', '.workspace-preview .nav-link', function() {
			jQuery('#create-workspace-modal-content').removeClass('ws-with-footer');
			_this.$createWorkspaceModal.find('.workspace-templates').removeClass('hide');
			_this.$createWorkspaceModal.find('.workspace-preview').remove();
			jQuery('#create-workspace-modal').find('#create-modal-title h2').text(_this.account_name);
		});

		jQuery(document).on('click.workspace_switcher', '.workspace-create .nav-link', function() {
			jQuery('#create-workspace-modal').find('#create-modal-title .draft-tag').remove();
			jQuery('#create-workspace-modal-content').removeClass('ws-with-footer');
			_this.$createWorkspaceModal.find('.workspace-templates').removeClass('hide');
			_this.$createWorkspaceModal.find('.workspace-create').remove();
		});

		jQuery(document).on('click.workspace_switcher', '.workspace-create #desc-link', function() {
			jQuery('.workspace-create').find('#desc-link, #desc-container').toggleClass('hide');
		});

		jQuery(document).on('click.workspace_switcher', '.show_ba_addon_popup .ba-addon-learn-more', function() {
			jQuery("#ba-trial-modal").click();
			window.ba_addon_from_switcher = true;
		});

		jQuery(document).on('click.workspace_switcher', '#ba_trial_addon_banner .fs-close', function() {
			jQuery("#ba-trial-dismiss-modal").click();
		});

		jQuery(document).on('click.workspace_switcher', '#cancel-ws-creation, #change-template', function() {
			jQuery('.workspace-templates').removeClass('hide');
			jQuery('#create-workspace-modal-content').removeClass('ws-with-footer');
			jQuery('.workspace-create').remove();
		});

		jQuery(document).on('click.workspace_switcher', '#create-workspace', function() {
			var workspaceName = jQuery('#ws-name').val();
			var $workspaceCreate = _this.$createWorkspaceModal.find('.workspace-create');
			var templateType = jQuery(this).data('template-type');
			var ticketType = jQuery('[name="ws-ticket-type"]').val();
			var templateData = _this.getWorkspaceTemplate(templateType);
			if($workspaceCreate.find('#create-form').valid() && !_this.checkWorkspaceExistWithSameName(workspaceName)) {
				jQuery('#create-workspace-modal-content').removeClass('ws-with-footer');
				_this.$createWorkspaceModal.append(HBSUtils.getTemplate('workspace/loader')({create: true}));
				$workspaceCreate.addClass('hide');
				var successHandler = function (response) {
					if(window.location.href.includes('/a/admin/workspaces')) {
						// dispatch event to ember page to update the state of workspaces
						document.dispatchEvent(new CustomEvent('workspaceCreated', { detail: jQuery.extend({}, response, { template_type: templateType })}));
					}
					++_this.totalWorkspaces;
					_this.shouldGetUpdatedWSData = true;
					_this.shouldGetUpdatedTemplateData = true;
					$workspaceCreate.remove();
					_this.handleWorkspaceCreation(response);
				}
				var requestData = {
					workspace: {
						name: workspaceName,
						description: jQuery('#ws-desc').val(),
						state: 'draft',
						template_type: templateType,
						preferences: { logo_id: ItilUtil.randomNumFromInterval(1,9), logo_icon: templateData ? templateData.logo_icon : '' },
						restricted: false,
						primary: false,
						workspace_logo: {}
					},
					user_ids: jQuery('#workspace_admins_field').select2('val').map(function(id) { return parseInt(id, 10) }),
					user_licenses: _this.getAddedRequestersWithLicense(),
					meta: {
						seed_data: jQuery('#sample-ws-data').is(':checked'),
					}
				};
				if(templateType == 'all_purpose') {
					jQuery.extend(requestData.workspace.preferences, { business_function: 'others' });
				} else if(templateType == 'blank_template') {
					var businessFunction = jQuery('#ws-business-function').val();
					jQuery.extend(requestData.workspace.preferences, { business_function: businessFunction });
					if (businessFunction === 'it') ticketType = null;
				}
				if (ticketType) {
					requestData.meta['ticket_type'] = ticketType;
				}
				_this.createWorkspace(requestData, successHandler);
			}
		});

		var wsNameInput, wsDataName;
		jQuery(document).on('keyup.workspace_switcher', '#updated-template-name', function(e) {
			wsNameInput = jQuery(e.target);
			wsDataName = wsNameInput.data('ws-name');
			jQuery('#ws-name-change-container #save-name-change').toggleClass('disabled', wsDataName == wsNameInput.val().trim());
		});

		jQuery(document).on('click.workspace_switcher', '.create-template-workspace, #save-name-change', function(e) {
			var wsData = jQuery(e.target).data();
			if(e.target.id === 'save-name-change') {
				wsData.name = _this.$createWorkspaceModal.find('#updated-template-name').val();
			}
			_this.handleQuickAddWSCreation(wsData);
		});

		jQuery(document).on('click.workspace_switcher', '.ws-suggested li, .explore-ws-list li', function(e) {
			var $selectedWorkspaceElm = e.target.nodeName == 'LI' ? jQuery(e.target) : jQuery(e.target).closest('li');
			if($selectedWorkspaceElm.length) {
				var wsData = $selectedWorkspaceElm.data();
				_this.removeSwitcherIntro();
				hideActiveMenu(); // hide workspace switcher - method exist in public/javascripts/utils.js
				_this.$createWorkspaceModal.find('.workspace-preview, .workspace-create, .workspace-loader').remove();
				jQuery('#ws-create').click();
				jQuery('#create-workspace-modal-content').addClass('ws-with-footer');
				_this.$createWorkspaceModal.append(HBSUtils.getTemplate('workspace/loader')({loading: true}));
				var selectedWorkspace = (_this.workspaceSwitcherData.exploreWorkspaces || []).find(function(ws){ return ws.template_type === wsData.templateType });
				if(selectedWorkspace) {
					_this.showWSTemplate(selectedWorkspace);
				} else if(_this.shouldGetUpdatedTemplateData) {
					_this.getTemplatesData(wsData.templateType);
					_this.shouldGetUpdatedTemplateData = false;
				}
			}
		});

		var eventDetail;
		jQuery(document).on('workspaceUpdated.workspace_switcher', function(event) {
			_this.shouldGetUpdatedWSData = true;
			eventDetail = event.originalEvent && event.originalEvent.detail;
			if(eventDetail && eventDetail.deleted) {
				--_this.totalWorkspaces;
			}
		});

		jQuery(document).on('click.workspace_switcher', '.explore-ws-header', function() {
			localStorage.setItem('isExploreWSTemplateExpanded', _this.$templateWorkspacesContainer.hasClass('collapsed'));
			_this.$workspaceSwitcherContent.find('#quick-add-collapse, #quick-add-expand').toggleClass('hide');
			_this.$workspaceSwitcherContent.find('.ws-suggested').toggleClass('hide');
			_this.$templateWorkspacesContainer.toggleClass('collapsed');
			_this.$workspaceSwitcherContent.scrollTop(_this.$workspaceSwitcherContent[0].scrollHeight);
		});

		jQuery(document).on('updateWorkspaceQuickAdd.workspace_switcher', function() {
			if(!_this.workspaceSwitcherData.workspaceInteractionData.remove_templates) {
				_this.shouldGetUpdatedTemplateData = true;
			}
		});

		jQuery(document).on('click.workspace_switcher', '.manage-ws-container', function() {
			_this.removeSwitcherIntro();
			_this.$switcherMenuOptionsContainer.hide();
			var switcherSidepane = jQuery(document).data("active-menu-element");
			jQuery(switcherSidepane).hide().css("visibility", "hidden");
			jQuery(jQuery(document).data("active-menu-parent")).removeClass("selected");
			jQuery(document).data({"active-menu": false});
		});

		jQuery(document).on('click.workspace_switcher', '#cancel-name-change', function() {
			_this.handleWorkspaceTemplateNameChange(false);
		});

		var $globalSettingsInfo, $primaryWorkspaceInfo, $newWorkspaceInfo;
		jQuery('#workspace-switcher-content').on('scroll',  _.debounce(function(){
			$globalSettingsInfo = jQuery('#global_settings');
			$primaryWorkspaceInfo = jQuery('#primary_workspace');
			$newWorkspaceInfo = jQuery('#new_workspace');
			if($globalSettingsInfo.is(':visible')) {
				_this.positionGlobalSettingsInfo($globalSettingsInfo);
			}
			if($primaryWorkspaceInfo.is(':visible')) {
				_this.positionPrimaryWorkspaceInfo($primaryWorkspaceInfo);
			}
			if($newWorkspaceInfo.is(':visible')) {
				_this.positionNewWorkspaceInfo($newWorkspaceInfo, $newWorkspaceInfo.data('wsId'), true);
			}
		}, 100));

		jQuery(document).on('click.workspace_switcher', '#next-guide-info', function() {
			var $popupBtn = jQuery(this);
			$popupBtn.closest('.feature-info-container').hide();
			var nextPopupData = $popupBtn.data();
			if((nextPopupData.next || '') === 'learn_more_ws') {
				_this.getLearnMorePopup(false);
			} else if(nextPopupData.next) {
				_this.triggerSliderMethod(nextPopupData.next);
				jQuery('#'+nextPopupData.next).show();
				_this.setPopupGuide(nextPopupData.next);
			}
		});

		jQuery(document).on('click.workspace_switcher', '#explore-workspace', function() {
			_this.$switcherBtn.trigger('click');
			jQuery('#ws-create-success-modal').modal('hide');
		});
		jQuery(document).on('click.workspace_switcher', '.ad-view-more', function() {
			jQuery(".admin-details .ad-hidden-admins").show();
			jQuery(".admin-details .ad-view-more").hide();
			jQuery(".admin-details .hide").show();
		});

		jQuery(document).on('click.workspace_switcher', '#workspace-intro-link', function() {
      _this.$switcherMenuOptionsContainer.hide();
      _this.$workspaceSwitcherContent.find('#switcher-menu-btn').removeClass('active-btn');
    });

		ItilUtil.addEventForNudgePopup();
	}
});
