var usersFormActions = ProtoClass.create({
	initialize: function(opts) {
		this.options = jQuery.extend(true,{},opts);
		this.fieldJSON = [];
		this.isSameAgent = false;
		this.userTZEle = jQuery('#user_time_zone');
		this.userLangEle = jQuery('#user_language');
		this.userData = {};
		this.userEmail = jQuery('#user_email');
		this.emailMessageBanner = jQuery('#message-banner');
		this.isFreshidV2EnabledEditPage = this.options.isFreshidV2Enabled && this.options.isEditPage;
		if(this.options.isFreshidV2Enabled) {
			this.maxSecondaryEmailsCount = 4;
			this.userDefaultImg = jQuery('.fid-v2-avatar .profile_pic img');
			this.avatarChangeOrUploadEle = jQuery('.avatar-options .avatar-text');
			this.avatarContainer = jQuery('.fid-v2-avatar');
			this.avatarRemoveEle = jQuery('.remove-avatar');
			if(this.options.isEditPage) {
				this.changedEmail = jQuery('#changed-email');
				this.emailChangeWarningBanner = jQuery('#email-change-warning-banner');
				this.changedEmailProceedBtn = jQuery('#change-email-proceed');
				this.changedEmailConfirmBtn = jQuery('#change-email-confirm');
				this.emailChangeForm = jQuery('#email-change-form');
				this.userDefaultImg.data('default-pic', this.userDefaultImg.data('src'));
			}
		}
		this.bindEvents();
	},
	getAgentData: function(email){
		var self = this;
		var data = {
			"new_email": email,
			"old_email": self.options.oldEmail
		};
		if(window.isMspClientModule) {
			data.for_agent = !self.options.isRequesterPage;
		}
		if(self.options.isRequesterPage) {
			data.user_id = self.options.userId;
		}
		self.hideLoaderIcon(false);
		privateApiAjax({
			url: API_V2_PATH + "/freshid/user_info",
			method: "GET",
			data: data,
			dataType: "json",
			success: function(data){
				if(self.options && self.options.isRequesterPage) {
					self.manageRequesterFreshId(data)
				} else {
					self.manageFreshIdContainer(data);
				}
			}
		});
	},
	hideLoaderIcon: function(showLoader) {
		if(this.isFreshidV2EnabledEditPage && !this.userEmail.hasClass('secondary-email-swapped')) {
			jQuery('.email-change-search').toggleClass('hide', showLoader);
		} else {
			jQuery('.loading-box').toggleClass('hide', showLoader);
		}
	},
	setAvatarChangeOption: function() {
		this.avatarChangeOrUploadEle.text(I18n.t('js_translations.change'));
		this.avatarRemoveEle.show();
	},
	setAvatarUploadOption: function() {
		this.avatarChangeOrUploadEle.text(I18n.t('js_translations.common.upload'));
		this.avatarRemoveEle.hide();
	},
	setProfileImage: function(image_url) {
		var $profile_image = this.options.isFreshidV2Enabled ? jQuery('#profile-image-container .avatar-pic img') : jQuery('.user-details-card .profile_pic');
		$profile_image.attr('data-src', image_url);
		setTimeout(function() {$profile_image.unveil(200);}, 1);
	},
	hideProfileHint: function(hideHint) {
		jQuery('.profile-image-hint-content, .avatar-options').toggleClass('hidden', hideHint);
	},
	manageFreshIdContainer: function(data) {
		var self = this;
		var userEmail = self.userEmail.val();
		var email_exist_error;
		var aliasTakenAndLoginAliasEnabled;
		if(!self.options.isFreshidV2Enabled) {
			var $fieldsContainer = jQuery('.fields-container');
			var $userDetailsCardContainer = jQuery('.user-details-card-container');
			var $profile_pic_container = jQuery('.profile-pic');
			var isSameAgentEmail = (self.options.currentEmail === userEmail);
			var isSameAgentEditPage = self.options.isEditPage && isSameAgentEmail;
			jQuery('.freshid-fields').html(HBSUtils.getTemplate('agents/freshid-agent-fields')({agent: data.user_info}));
		} else {
			self.userData = data;
		}
		aliasTakenAndLoginAliasEnabled = self.options.isLoginWithAliasEnabled && data.user_alias_taken;
		self.hideLoaderIcon(true);
		if(data.user_info || (self.options.isFreshidV2Enabled && (data.existing_user || (aliasTakenAndLoginAliasEnabled)))) {
			if(self.options.isFreshidV2Enabled) {
				if(self.options.isEditPage) {
					if(data.existing_user) {
						email_exist_error = I18n.t('js_translations.email_already_in_use')+' '+'<a href="'+data.profile_url+'" rel="noreferrer noopener" target="_blank" class="visit-profile">'+I18n.t('js_translations.visit_their_profile')+'</a>';
						self.showEmailChangeBanner(email_exist_error, 'error');
					} else if(aliasTakenAndLoginAliasEnabled) {
						self.showEmailChangeBanner(I18n.t('js_translations.alias_passed_instead_email'), 'error');
						this.changedEmailProceedBtn.attr('disabled', true);
					} else {
						self.showEmailChangeBanner(I18n.t('js_translations.user_exist_in_org'), 'warning');
						self.confirmUpdatedEmail(true);
					}
				} else {
					if(data.user_info) {
						self.setFidFieldValues(data.user_info);
						self.changeTZandLangFields(data.user_info, false, false, false, true);
						self.setProfileImage(data.user_info.profile_image);
						self.setAvatarChangeOption();
					} else {
						jQuery('.fields-container input').val('');
						self.changeTZandLangFields(self.options.defaultAccountValues, false, false);
						self.setProfileImage(PROFILE_BLANK_THUMB_PATH);
					}
					if(data.existing_user || aliasTakenAndLoginAliasEnabled) {
						self.manageAllFields(false);
						self.hideProfileHint(true);
						if(data.existing_user) {
							self.showWarningBanner(data.profile_url);
						} else {
							self.showWarningBanner('', true);
						}
					} else {
						self.manageAllFields(true);
						self.hideProfileHint(false);
						self.showInfoBanner();
					}
				}
			} else {
				// User exists in Account or Org
				self.setProfileImage(data.user_info.profile_image);
				if (data.existing_user) {
					// User exists in Account and org
					$userDetailsCardContainer.slideDown();
					if(!self.options.isFreshidV1Enabled) {
						if(isSameAgentEmail) {
							if(data.org_admin || self.options.loggedInUser === userEmail) {
								self.displayProfileUrlInfo(true, I18n.t('js_translations.edit_profile'), data.profile_url);
							}  else {
								self.displayProfileUrlInfo(false);
							}
						} else {
							self.displayProfileUrlInfo(true, I18n.t('js_translations.visit_agent_profile'), data.profile_url);
						}
					}
					if(!isSameAgentEmail) {
						self.showWarningBanner();
					} else {
						self.removeBanner();
					}
					$fieldsContainer.hide();
					$profile_pic_container.toggleClass('hide', self.options.isFreshidV1Enabled);
					if(isSameAgentEditPage) {
						self.manageAllFields(true);
						self.manageFreshIdFields(false);
					} else {
						self.manageAllFields(false);
					}
					if(self.options.isFreshidV2Enabled) {
						self.changeTZandLangFields(data.user_info, true, isSameAgentEditPage, (data.org_admin || (self.options.loggedInUser === userEmail)));
					}
				} else {
					// User exists in Org
					$userDetailsCardContainer.slideDown();
					jQuery('.visit-fw-banner').addClass('hide');
					self.showInfoBanner();
					$fieldsContainer.hide();
					$profile_pic_container.toggleClass('hide', true);
					self.manageAllFields(true);
					self.manageFreshIdFields(false);
					if(self.options.isFreshidV2Enabled) {
						self.changeTZandLangFields(data.user_info, true, true, data.org_admin);
					}
				}
			}
		} else {
			// New user
			if(self.options.isFreshidV2Enabled) {
				//Handled case when email changed to a new user email.
				if(self.options.isEditPage) {
					self.showEmailChangeBanner(I18n.t('js_translations.new_email_change_agent'), 'warning');
					self.confirmUpdatedEmail(true);
					self.emailChangeForm.addClass('initial-user');
				} else {
					self.removeBanner();
					self.manageAllFields(true);
					self.manageFreshIdFields(true);
					self.hideProfileHint(false);
					self.setProfileImage(PROFILE_BLANK_THUMB_PATH);
					self.setAvatarUploadOption();
					jQuery('#user_avatar_attributes__destroy').val('0');
					self.changeTZandLangFields(self.options.defaultAccountValues, false, false);
				}
			} else {
				self.manageAllFields(true);
				self.manageFreshIdFields(true);
				$userDetailsCardContainer.slideUp();
				$fieldsContainer.show();
				$profile_pic_container.toggleClass('hide', !self.options.isFreshidV1Enabled);
				if(self.options.isFreshidV2Enabled) {
					//Case when existing user id details is auto filled from freshid and then email changed to a new user.
					self.changeTZandLangFields(self.options.defaultAccountValues, false, false);
				}
			}
		}
		if(window.isMspClientModule) {
			self.checkClientField(data);
		}
	},
	displayProfileUrlInfo:function(showUrl, bannerText, profile_url) {
		jQuery('.edit-profile-link').toggleClass('hide',!showUrl);
		jQuery('.edit-profile-info').toggleClass('hide',showUrl);
		if(showUrl) {
			jQuery('.user-profile-url').attr('href', profile_url).text(bannerText);
		} 
	},  
	manageFreshIdFields: function(enable){
		jQuery('.fields-container input').attr('disabled', !enable);
		jQuery('.fields-container').toggleClass('hide', !enable);
		if(enable) {
			jQuery('.fields-container input').val('');
		}
	},

	manageAllFields: function(enable){
		if(this.options.isFreshidV2Enabled) {
			var $agentForm = jQuery('#agent_form');
			var $agentFormLinks = $agentForm.find('a:not(.visit-profile)');
			$agentForm.find('input:not(#user_email, #agent-fulltime-radio-btn, #user_client), textarea, button, select, .redactor_editor, #add-role, .controls a').attr('disabled', !enable);
			jQuery('.select2-choices, .select2-choice, .date-input-field, .icon_remove, .clear-date, .remove-agent, .convert-btn-menu, .controls a').toggleClass('disabled-field', !enable);
			jQuery('.redactor_editor').attr('contenteditable', enable);
			jQuery('#agent-form-modal-submit').toggleClass('disabled', !enable);
			if(enable) {
				$agentFormLinks.removeAttr('tabindex');
			} else {
				$agentFormLinks.attr('tabindex', -1);
			}
			jQuery('#business_hour_dropdown').attr('disabled', !(enable && this.options.workSchedulePrivilege));
		} else {
			jQuery('input').not('#user_email').toggleClass('disabled', !enable);
			jQuery('.controls a, .controls button, textarea, .agent_checkbox, #add-role, .redactor_editor, .select2-choices, .add_agents_list, .icon_remove, .btn-primary, .clear-date').toggleClass('disabled', !enable);
		}	
	},

	disableTZandLangField: function(disable, showTooltip, hasEditPermission){
		jQuery('.show_freshid_field .select2-choice').toggleClass('disabled-field disabled', disable);
		jQuery('.freshid-field-tooltip').toggleClass('hide', !showTooltip);
		if(showTooltip){
			var no_permission_info = I18n.t('js_translations.agent_req_profile_card.only_modified_by_org_admin');
			jQuery('.freshid-field-tooltip.lang-tooltip').attr('data-original-title', hasEditPermission ? I18n.t('js_translations.fresh_id_field_info.language_info') : no_permission_info);
			jQuery('.freshid-field-tooltip.tz-tooltip').attr('data-original-title', hasEditPermission ? I18n.t('js_translations.fresh_id_field_info.time_zone_info') : no_permission_info);
		}
	},

	changeTZandLangFields: function(userData, disable, showTooltip, hasEditPermission, setExistingUserData){
		if(disable || this.options.isFreshidV2Enabled && setExistingUserData){
			userData.time_zone = userData.time_zone ? userData.time_zone : this.options.defaultAccountValues.time_zone;
			userData.language = userData.locale;
		}
		this.disableTZandLangField(disable, showTooltip, hasEditPermission);
		this.setLangTZValues(userData);
	},

	setLangTZValues: function(fid_user_info){
		this.userLangEle.val(fid_user_info.language).trigger('change');
		this.userTZEle.val(unescapeHtml(fid_user_info.time_zone)).trigger('change');
	},

	resetChangeEmailModal: function() {
		this.emailChangeWarningBanner.empty();
		this.confirmUpdatedEmail(false);
		this.changedEmailProceedBtn.attr('disabled', true);
	},

	confirmUpdatedEmail: function(proceedEmail) {
		this.changedEmail.attr('disabled', proceedEmail);
		this.changedEmailProceedBtn.toggleClass('hide', proceedEmail);
		jQuery('.updated-email-container, #change-email-confirm').toggleClass('hide', !proceedEmail);
	},

	bindEvents: function(){
		var self = this,
			$agentForm = jQuery('#agent_form'),
			userFidData;
		if(self.options.isFreshidEnabled && !self.options.isDeactiveUser) {
			jQuery('body').on("change.user_form", '#user_email', function(event, param){
				if(!param && jQuery(this).valid()) {
					self.getAgentData(jQuery(this).val());
					if(self.options && self.options.isRequesterPage && self.options.currentEmail !== self.userEmail.val()) {
						jQuery('#primary_email_changed').val(true);
					} else {
						jQuery('#primary_email_changed').val(false);
					}
				}
			});
		}

		jQuery('#agent_submit, #agent-form-modal-submit').on('click', function(e){
			if(jQuery('#user_belongs_to_workspace_ids').val() === '') {
				self.showClientError();
				return false;
			}
			if(!self.isSameAgent) {
				var $agentFilter = jQuery('#agent-condition-criteria');
				var $roleIds = jQuery('#user_role_ids');
				e.preventDefault();
				if($agentFilter.find('.filter-row').length != 0) {
					jQuery('#user_role_ids_error').addClass('hide');
					var getDataOpts = {'get_data': true, 'fieldsJSON': self.fieldJSON,'no_value_ops_list': self.no_value_ids,'multiSelectOps_list': ["2"] };
					var rolesData = $agentFilter.conditionFilter(getDataOpts);
					if(rolesData.length >= 1){
						$roleIds.val(ItilUtil.jsonStringifyWrapper(rolesData));
						$agentForm.submit();
					}
				} else {
					$roleIds.val('');
					noRoleError();
				}
			}
		});

		if(self.isFreshidV2EnabledEditPage) {
			jQuery('.change-email-container').on('click', function(){
				jQuery('#change-user-email').click();
			});

			self.changedEmail.on('keyup', function(){
				self.changedEmailProceedBtn.attr('disabled', !self.changedEmail.valid());
			});

			jQuery('.updated-email-container').on('click', function(){
				jQuery(this).addClass('hide');
				self.changedEmail.removeAttr('disabled').focus();
				self.changedEmailProceedBtn.removeClass('hide');
				self.changedEmailConfirmBtn.addClass('hide');
			});

			jQuery('#change-email-cancel').on('click', function() {
				self.resetChangeEmailModal();
			})

			self.changedEmailProceedBtn.on('click', function() {
				changedEmailValue = self.changedEmail.val();
				self.emailChangeWarningBanner.empty();
				self.emailChangeForm.removeClass('initial-user');
				if(self.changedEmail.valid()) {
					if(self.options.currentEmail == changedEmailValue) {
						var email_exist_error = I18n.t('js_translations.email_already_in_use')+' '+'<a href="/users/'+self.options.initialUserFidDetails.user_id+'" rel="noreferrer noopener" target="_blank" class="visit-profile">'+I18n.t('js_translations.visit_their_profile')+'</a>';
						self.showEmailChangeBanner(email_exist_error, 'error');
					} else {
						self.getAgentData(changedEmailValue);
					}
				}
			});

			self.changedEmailConfirmBtn.on('click', function() {
				self.userEmail.val(self.changedEmail.val());
				if(self.emailChangeForm.hasClass('initial-user')) {
					self.setFidFieldValues(self.options.initialUserFidDetails, true);
					self.setLangTZValues(self.options.initialUserFidDetails);
					self.setProfileImage(self.userDefaultImg.data('default-pic'));
					self.emailChangeForm.removeClass('initial-user');
				} else {
					userFidData = self.userData;
					self.setFidFieldValues(userFidData.user_info);
					self.changeTZandLangFields(userFidData.user_info, false, false, false, true);
					self.setProfileImage(userFidData.user_info.profile_image);
				}
				self.setAvatarChangeOption();
				jQuery('#change-user-email-modal').modal('hide');
				self.resetChangeEmailModal();
			});
		}

		noRoleError = function(){
			jQuery('#user_role_ids_error').removeClass('hide');
		}

		$agentForm.on('keypress', function(e){
			if(e.which === ItilUtil.KEYS.ENTER && (!e.target.classList.contains('redactor_editor') && (e.target.tagName !== 'TEXTAREA'))){
				e.preventDefault();
			}
		});

		if(!self.options.isRequesterPage) {	
			if(!self.options.isEditPage) {	
				jQuery('body').on('change.user_form', '#user_department_id', function () {	
					ItilUtil.disableDepartmentHead('#user_department_id');
				});	
			}	
			else	
			{	
				ItilUtil.userDepartmentAndTicketPermissionEvents('#user_department_id',self.options.departmentHead);
			}	
		}
		jQuery('body').on("pjax:start.user_form", function() {
			jQuery('body').off(".user_form");
		});
	},

	showWarningBanner: function(profileUrl, loginAliasEnabled = false) {
		var content;
		if(loginAliasEnabled) {
			content = I18n.t('js_translations.alias_passed_instead_email');
		} else {
			if(this.options.isFreshidV2Enabled) {
				content = I18n.t('js_translations.user_exist_same_acc')+' '+ '<a href="'+profileUrl+'" rel="noreferrer noopener" target="_blank" class="visit-profile">'+I18n.t('js_translations.visit_their_profile')+'</a>';
				this.avatarContainer.addClass('move-avatar-top');
			} else {
				content = I18n.t('js_translations.user_exist_same_acc');
			}
		}
		this.emailMessageBanner.fsBanner({
			content: content,
			canClose: false,
			type: 'warning'
		});
	},

	showInfoBanner: function() {
		if(this.options.isFreshidV2Enabled) {
			this.avatarContainer.addClass('move-avatar-top');
		}
		this.emailMessageBanner.fsBanner({
		  content: I18n.t('js_translations.user_exist_other_acc'),
		  canClose: false,
		  type: 'info'
		});
	},
	removeBanner: function() {
		if(this.options.isFreshidV2Enabled) {
			this.avatarContainer.removeClass('move-avatar-top');
		}
		this.emailMessageBanner.empty();
	},

	showEmailChangeBanner: function(bannerContent, type) {
		this.emailChangeWarningBanner.fsBanner({
			content: bannerContent,
			canClose: false,
			type: type
		});
	},

	removeExistingSecondaryEmails: function(addNewMail) {
		if(this.options.isLoginWithAliasEnabled) {
			jQuery(".freshid-emails").empty();
			addNewMail.removeClass('disabled').click();
		}
	},

	manageRequesterFreshId: function(data) {
		var self = this,
			userInfo = data.user_info,
			$requesterFreshIdFields = jQuery('#user_first_name, #user_last_name, #user_job_title, #user_phone, #user_mobile'),
			isSameRequesterEmail = (self.options.currentEmail === self.userEmail.val()),
			isSecondaryEmailSwapped = this.userEmail.hasClass('secondary-email-swapped'), //in requester edit page secondary email can be set as primary email, handled it using this class 'secondary-email-swapped'
			email_exist_error;
		var aliasExistAndLoginAliasEnabled = self.options.isLoginWithAliasEnabled && data.user_alias_taken;
		var $addNewEmail =  jQuery('#add_new_mail');
		if(!self.options.isFreshidV2Enabled) {
			var isSameRequesterEditPage = self.options.isEditPage && isSameRequesterEmail;
			var $userDetailsCardContainer = jQuery('.user-details-card-container');
			var $freshIdFields = jQuery('.freshid-default-fields>li:not(.show_freshid_field)');
			jQuery('.freshid-fields').html(HBSUtils.getTemplate('agents/freshid-agent-fields')({agent: data.user_info}));
		} else {
			self.userData = data;
		}
		self.hideLoaderIcon(true);
		if(data.user_info || (self.options.isFreshidV2Enabled && (data.existing_user || (aliasExistAndLoginAliasEnabled)))) {
			if(self.options.isFreshidV2Enabled) {
				if(self.options.isEditPage && !isSecondaryEmailSwapped) {
					if(aliasExistAndLoginAliasEnabled) {
						self.showEmailChangeBanner(I18n.t('js_translations.alias_passed_instead_email'), 'error');
						this.changedEmailProceedBtn.attr('disabled', true);
					} else {
						if(data.existing_user) {
							email_exist_error = I18n.t('js_translations.email_already_in_use')+' '+'<a href="'+data.profile_url+'" rel="noreferrer noopener" target="_blank" class="visit-profile">'+I18n.t('js_translations.visit_their_profile')+'</a>';
							self.showEmailChangeBanner(email_exist_error, 'error');
						} else {
							self.showEmailChangeBanner(I18n.t('js_translations.user_exist_in_org'), 'warning');
							self.confirmUpdatedEmail(true);
						}
					}
				} else {
					if(data.user_info) {
						self.setFidFieldValues(data.user_info);
						self.changeTZandLangFields(data.user_info, false, false, false, true);
						self.setProfileImage(data.user_info.profile_image);
						self.setAvatarChangeOption();
					} else {
						self.removeExistingSecondaryEmails($addNewEmail);
						$requesterFreshIdFields.val('');
						self.changeTZandLangFields(self.options.defaultAccountValues, false, false);
						self.setProfileImage(PROFILE_BLANK_THUMB_PATH);
					}
					if(isSecondaryEmailSwapped) {
						self.userEmail.removeClass('secondary-email-swapped');
					}
					if((data.existing_user && !isSameRequesterEmail) || (aliasExistAndLoginAliasEnabled)) {
						self.disableAllRequesterFields(true);
						if(this.options.isLoginWithAliasEnabled) {
							$addNewEmail.addClass('disabled');
						}
						self.hideProfileHint(true);
						if(aliasExistAndLoginAliasEnabled) {
							self.showWarningBanner("", true);
						} else {
							self.showWarningBanner(data.profile_url);
						}
					} else {
						self.disableAllRequesterFields(false);
						self.hideProfileHint(false);
						if(!isSameRequesterEmail) {
							self.showInfoBanner();
						}
					}
				}
			} else {
				// User exists in Account or Org
				self.setProfileImage(data.user_info.profile_image);

				if(data.existing_user) {
					//  User exists in Account and Org
					$userDetailsCardContainer.slideDown();
					if(isSameRequesterEmail) {
						if(data.org_admin) {
							self.displayProfileUrlInfo(true, I18n.t('js_translations.edit_profile'), data.profile_url);
						}  else {
							self.displayProfileUrlInfo(false);
						}
						self.removeBanner();
					} else {
						self.displayProfileUrlInfo(true, I18n.t('js_translations.visit_agent_profile'), data.profile_url);
						self.showWarningBanner();
					}
					$freshIdFields.hide();
					if(isSameRequesterEditPage) {
						self.disableAllRequesterFields(false);
						self.addAttributeDisabled($requesterFreshIdFields, true);
					} else {
						self.disableAllRequesterFields(true);
					}
					if(self.options.isFreshidV2Enabled){
						self.changeTZandLangFields(data.user_info, true, isSameRequesterEditPage, data.org_admin);
					}
				} else {
					// User exists in Org only
					$userDetailsCardContainer.slideDown();
					jQuery('.visit-fw-banner').addClass('hide');
					self.showInfoBanner();
					$freshIdFields.hide();
					self.disableAllRequesterFields(false);
					self.setFidFieldValues(userInfo);
					if(self.options.isFreshidV2Enabled){
						self.changeTZandLangFields(data.user_info, true, true, data.org_admin);
					}
				}
			}
		} else {
			//  New user
			if(self.options.isFreshidV2Enabled) {
				if(self.options.isEditPage) {
					if(isSecondaryEmailSwapped) {
						self.setFidFieldValues(self.options.initialUserFidDetails, true);
						self.setLangTZValues(self.options.initialUserFidDetails);
						self.setProfileImage(self.userDefaultImg.data('default-pic'));
						self.setAvatarChangeOption();
						self.removeBanner();
						self.userEmail.removeClass('secondary-email-swapped');
					} else {
						self.showEmailChangeBanner(I18n.t('js_translations.new_email_change'), 'warning');
						self.confirmUpdatedEmail(true);
						self.emailChangeForm.addClass('initial-user');
					}
				} else {
					self.removeExistingSecondaryEmails($addNewEmail);
					self.removeBanner();
					$requesterFreshIdFields.val('');
					jQuery('#user_avatar_attributes__destroy').val('0');
					self.changeTZandLangFields(self.options.defaultAccountValues, false, false);
					self.setProfileImage(PROFILE_BLANK_THUMB_PATH);
					self.setAvatarUploadOption();
					self.hideProfileHint(false);
					self.disableAllRequesterFields(false);
				}
			} else {
				$userDetailsCardContainer.slideUp();
				$freshIdFields.show();
				self.disableAllRequesterFields(false);
				self.addAttributeDisabled($requesterFreshIdFields, false);
				self.changeTZandLangFields(self.options.defaultAccountValues, false, false);
			}
		}
	},

	setFidFieldValues: function(userData, initialFidFields = false) {
		jQuery('#user_first_name').val(userData.first_name);
		jQuery('#user_last_name').val(userData.last_name);
		jQuery('#user_job_title').val(userData.job_title);
		jQuery('#user_phone').val(userData.phone);
		jQuery('#user_mobile').val(userData.mobile);
		if(this.options.isLoginWithAliasEnabled && initialFidFields && userData.secondary_emails && userData.secondary_emails.length != 0 && this.options.isRequesterPage) {
			jQuery('.user_emails').empty();
			userData.secondary_emails.forEach(function (emailData, index){
				jQuery('ul.user_emails').append(jQuery(JST["app/contacts/email_template"]({
					"number" : index + 1,
					"value" : emailData.email_value,
					"email_id" : emailData.email_id,
					"primary" : false,
					"verified" : emailData.verified,
					"set_fid_initial_fields" : true,
					"disabledclass" : "",
					"freshIdEnabled" : true
				})))
			})
		} else {
			if(this.options.isLoginWithAliasEnabled && userData.secondary_emails && userData.secondary_emails.length != 0 && this.options.isRequesterPage) {
				jQuery('.user_emails').empty();
				userData.secondary_emails.forEach(function (eml){
					// As secondary emails are also considered in the org level we need to autofill if the user is already present in the org.
					window.App.Contacts.Contact_form.renderNewEmail(eml);
				});
				if(userData.secondary_emails.length >= this.maxSecondaryEmailsCount) {
					jQuery('.ue_add_email').hide();
				} else {
					jQuery('.ue_add_email').show();
					jQuery('#add_new_mail').removeClass('disabled');
				}
			}
		}
		if(this.options.isFreshidV2Enabled) {
			jQuery('#user_avatar_attributes__destroy').val('0');
		}
	},

	addAttributeDisabled: function($requesterFreshIdFields, disable) {
		$requesterFreshIdFields.attr('disabled', disable);
		if(!disable) {
			$requesterFreshIdFields.val('');
		}
	},

	rolesFilterInit: function(options, rolesOpts) {
		var choices = [];
		var choicelist = ["0","1","2","3"];
		var no_value_ids = ['0', '1', '3'];
		var options_text = {
			"0" : I18n.t('js_translations.filter_component.agent_operators.all_groups'),
			"1" : I18n.t('js_translations.filter_component.agent_operators.'+ (rolesOpts.agent_assignability_enabled ? 'member_of_groups_observer_enabled' : 'member_of_groups')),
			"2" : I18n.t('js_translations.filter_component.agent_operators.groups'),
			"3" : I18n.t('js_translations.filter_component.agent_operators.items_assigned'),
		};

		var contents = {
			'default': I18n.t('js_translations.filter_component.placeholders.default'),
			'add_condition': I18n.t('js_translations.filter_component.placeholders.add_role'),
			'not_found': I18n.t('js_translations.filter_component.placeholders.not_found'),
			'incomplete_field': I18n.t('js_translations.filter_component.placeholders.incomplete_field'),
			'invalid_filter': I18n.t('js_translations.filter_component.placeholders.invalid_filter'),
		};

		this.isSameAgent = rolesOpts.select2RowOpts.isSameAgent;
		if( rolesOpts.isAdvanceAccessCont && (rolesOpts.isEditPage && rolesOpts.groups.length != 0) ) {
			choices = rolesOpts.groups;
		} else {
			choicelist = _.without(choicelist, '2');  
		}

		jQuery.each(options, function(key,val){
			if(rolesOpts.adminIds.indexOf(parseInt(this.name)) != -1){
				this.field_type = 'admin_role';
			}
			val.choices = choices;
		});

		this.fieldJSON = options;
		this.no_value_ids = no_value_ids;

		var options_list = {
			'choicelist': choicelist,
			'admin_role': '0' 
		};
		var filterOptions = {
			'fieldsJSON': options,
			'captureAutocompleteText': true,
			'unique_selection': true,
			'agentRolesFilter': true,
			'disable_default_input': 'disabled',
			'set_data': rolesOpts.existingRoles,
			'isAdvanceAccessEnabled': rolesOpts.isAdvanceAccessCont,
			'multiSelectOps_list': ["2"], // all the operators list
			'no_value_ops_list': no_value_ids,
			'ops_list': options_list,
			'ops_text': options_text,
			'placeholders': contents,
			'un_selected_choices': rolesOpts.allGroups
		};

		jQuery('#agent-condition-criteria').conditionFilter(filterOptions);
		rolesOpts.select2RowOpts.filterOpts = filterOptions;
		var select2ConstructRow = new select2RowConstruct();
		select2ConstructRow.init(rolesOpts.select2RowOpts);
		
		if(rolesOpts.select2RowOpts.isSameAgent && rolesOpts.isEditPage ) {
			jQuery('#agent-condition-criteria').off('click.filter').addClass('self-disabled');
			jQuery('#agent-condition-criteria_btn').remove();
			jQuery('.filter').addClass('tooltip').attr({'data-original-title': I18n.t('js_translations.filter_component.agent_operators.edit_role_permission')});
		}
		if(rolesOpts.isDeactiveUser) {
			jQuery('#agent-condition-criteria').find('.filter-row .filter, .remove-filter-row, .add-filter-row').addClass('disabled');
		}
	},

	disableAllRequesterFields: function(disable) {
		if(this.options.isFreshidV2Enabled) {
			jQuery('#requester_form').find('input:not(#user_email), textarea, button, .controls a, select').attr('disabled', disable);
			jQuery('.remove_pad, #set-primary-mail').toggleClass('disabled-icon', disable);
			jQuery('.select2-choices, .select2-choice, .date-input-field, .clear-date').toggleClass('disabled-field', disable);
		} else {
			jQuery('#add_new_mail, .remove_pad, .add_pad, #set-primary-mail').toggleClass('disabled-icon', disable);
			jQuery('#requester_form .btn-primary, li.checkbox label, .controls button').toggleClass('disabled', disable);
			jQuery('input:not(#user_email, #user_submit), .controls a:not(#add_new_mail, #set-primary-mail, .select2-search-choice-close), textarea, .select2-choices').toggleClass('disabled-field', disable);
		}
	},
	isEmpty: function(el) {
		return	!jQuery.trim(el.html())
	},

	checkClientField: function(data) {
		if(!data.client_name || !data.client_id) {
			this.showClientError();
			this.manageAllFields(false);
		}
	},

	showClientError: function() {
			// Trigger error in email field if client name is not present
			var validator = jQuery('#agent_form').validate();
			var errors = { 'user[email]': I18n.t('js_translations.email_client_error') };
			validator.showErrors(errors);
	}
});
