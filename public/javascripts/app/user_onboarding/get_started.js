var UserOnboarding = ProtoClass.create({
  init: function() {

    //Loading and Progress
    jQuery(".onboarding-process").html(jQuery("#onboarding-loading").html());
    classes = ["border-right", "border-right border-bottom", "border-right border-bottom border-left", "full-border"];
    ONBOARDING_AJAX_URLS = {
      "get_onboarding_progress": "/admin/getting_started/onboarding_progress",
      "get_onboarding_template": "/admin/getting_started/onboarding_template",
      "demo_email": "/admin/account_additional_settings/demo_email",
      "get_started_steps_progress_status": '/admin/getting_started/progress',
      "change_helpdesk_url": '/admin/getting_started/change_helpdesk_url'
    }

    //Load templates
    jQuery(".started-items label").on("click", function() {
	   var ele = jQuery(this),
		   eleClass = ele.attr("class").split(" ")[0];
      if(!ele.hasClass("active")) {
        jQuery(".onboarding-process").html(jQuery("#onboarding-loading").html());
        jQuery(".started-items").find("label").removeClass("active");
        var reqData = {
          url: ONBOARDING_AJAX_URLS.get_onboarding_template,
          data: {'element': eleClass}
        };
        user_onboarding.ajaxRequest(reqData).then(function(response){
	    	jQuery(".onboarding-process").html(response);
			ele.addClass("active");
        });
      }
    });

    jQuery(".setup-items .title").on("click", function() {
      var eleClass = ".setup-items" ,
          parEle = jQuery(this).closest(eleClass),
          sibEle = parEle.siblings(eleClass),
          ele = jQuery(this),
          sibEleDownArrow = sibEle.find(".title span.ficon-arrow-up");
      ele.find("span").toggleClass("hide");
      parEle.find(".items").slideToggle();

      if(!sibEleDownArrow.hasClass("hide")) {
        sibEle.find(".title span").toggleClass("hide");
        sibEle.find(".items").slideToggle();
      }
    });

    jQuery(".getDemo").on("click", function(ev){
      var demoBtn = jQuery(this);
      demoBtn.addClass("loading");
      ev.preventDefault(); //Need to send an email
      user_onboarding.ajaxRequest({url: ONBOARDING_AJAX_URLS.demo_email, type: "POST"}).then(function(response){
        if(response.status) {
          demoBtn.removeClass("loading");
          demoBtn.addClass("disabled");
          demoBtn.text(I18n.t("js_translations.user_onboarding.demo_req"));
        } else {
          demoBtn.removeClass("loading")
        }
      })
    });

    jQuery("#same_data_modal .close").on("click", function(){
      jQuery("#same_data_modal").modal("hide");
    });

    jQuery("body").on("hidden", "#same_data_modal", function(){
      jQuery("#userOnboardingModal").css("pointer-events", "auto");
      jQuery("#same_data_modal, #userOnboardingModal").modal("hide");
    });

    if(user_onboarding.is_ws_onboarding){
      jQuery('body').addClass('ws_onboarding_body');
      jQuery('.ws_onboarding_body').on('click', '.modal-header .close', function() {
        jQuery('body').removeClass('ws_onboarding_body');
      });
      jQuery('.ws-onboarding-progress .continue_btn').on('click', '#continue', function() {
        jQuery('body').addClass('ws_onboarding_body');
      });
      jQuery('#continue-progress-banner .banner-content').on('click', '#continue_setup', function() {
        jQuery('body').addClass('ws_onboarding_body');
      });
    }

      jQuery('body').addClass('onboarding_v2_body');

      jQuery(".onboarding_v2_body").on("click", ".modal-header .close", function () {
          jQuery('.onboarding_v2_body').removeClass('onboarding_v2_body');
      });

      jQuery(".onboarding_v2").on("click", ".do-later", function () {
          var lastStep = jQuery(".onboarding-left-nav label:not(.completed)").last(),
              lastStepClass = lastStep.attr("class").split(" ")[0],
              activeLabel = jQuery('.onboarding-left-nav label.active');
          if (activeLabel.hasClass(lastStepClass)) {
              jQuery('#userOnboardingModal').modal('hide');
          } else {
              if (activeLabel.closest('.started-items').length > 0) {
                  nextUncompletedStep = activeLabel.parent().nextAll().find('label:not(.completed)');
                  if (nextUncompletedStep.length > 0) {
                      nextUncompletedStep.first().click();
                  }
              } else {
                  activeLabel.parent().nextAll().find('label:not(.completed)').first().click();
              }
          }
      });

    user_onboarding.getOnboardingTemplate(1);
	},

  validEmail:function(emails){
     var emailArray = emails.split(",");
     var filter = /\b[-a-zA-Z0-9.'’_%+]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,15}\b/;
     for(var e=0;e < emailArray.length;e++)
     {
      var email = this.extract_email(emailArray[e]);
      if(filter.test(email)){
          return true;
      }
      else{
          return false;
      }
     }
  },

  extract_email:function(email){
   email_match = email.match(/<(.+?)>/);
    if(email_match!=null){email = email_match[1];}
    return email;
  },

  isEmpty:function(val){
    var empty_string = /^\s*$/;
    return empty_string.test(val);
  },

  getOnboardingTemplate: function(updateProgress) {
    var reqData;
    if(user_onboarding.isGetStartedEmailConfigOauthEnabled()){
      reqData = {
        url: ONBOARDING_AJAX_URLS.get_onboarding_progress,
        data: {"request_for": "oauth_setup_email_template"}
      };
    }else{
      reqData = {
        url: ONBOARDING_AJAX_URLS.get_onboarding_progress,
        data: {"request_for": "template"}
      };
    }
    user_onboarding.ajaxRequest(reqData).then(function(response){
      jQuery(".onboarding-process").html(response);
      if(user_onboarding.isGetStartedEmailConfigOauthEnabled()){
          jQuery("#existingEmail").click();
      }
      if(updateProgress == 1) {
        user_onboarding.updateProgressDetails();
      }
    }).catch(function(error){
      console.log(error);
    })
  },

  isGetStartedEmailConfigOauthEnabled: function(){
    var oauthEnabled = ItilUtil.sessionStorage.get("gs_ec_oauth_enabled");
    if(oauthEnabled !== null && oauthEnabled){
      return true;
    }
    return false;
  },

  updateProgressDetails: function() {
    var reqData = {
      url: ONBOARDING_AJAX_URLS.get_onboarding_progress,
      data: {"request_for": "score"}
    }
    user_onboarding.ajaxRequest(reqData).then(function(response) {
      if(response != null) {
				if((response.completed != response.total) ) {
					user_onboarding.updateStepsStatus(response);
				}
        else if(response.completed == response.total) {
            jQuery(".setup-items").slideUp();
          jQuery(".get-started-info.in-progress").fadeOut();
          jQuery(".get-started-info.completed").fadeIn();
          user_onboarding.getOnboardingTemplate(0);
				}
      }
    });
  },

	updateStepsStatus:  function(response) {
		jQuery(".in-progress .progress-info").text(response.completed_text);
        jQuery('.setup-items .progress-info').text(response.completed_text);

		var completedPer;
		if(response.completed != 0) {
			completedPer = (response.completed * 100)/response.total;
			completedPer = (Math.round(completedPer / 10) * 10);

			jQuery(".all_progress_text, #nuo-progress-text").text(completedPer+"%");
			jQuery(".all_progress").addClass(classes[response.completed - 1]);
			for(var item in response.onboarding_data) {
				// below config handling will be removed after ws preview is enabled for all users
				var wsPreviewItemMap = {
					"create_workspace": "create_workspace_insetup",
					"publish_workspace_v2": "publish_workspace_insetup_v2"
				}
				item = wsPreviewItemMap[item] || item;
				jQuery(".started-items label."+item).addClass("completed");
				jQuery(".started-items label."+item+" span").addClass("icon-checkmark2");
			} 
		} else {
			jQuery(".all_progress_text, #nuo-progress-text").text("0%");
		}
        jQuery('.progress-circle-meter').attr('stroke-dasharray', completedPer+' 100');

	},

  increaseProgress: function(completed_item, item_value) {
    privateApiAjax({
        type: "POST",
        dataType: 'JSON',
        url: ONBOARDING_AJAX_URLS.get_started_steps_progress_status,
        data: ItilUtil.jsonStringifyWrapper({"completed_item": completed_item, "workspace_id": user_onboarding.workspace_id, "item_value": item_value}),
        success: function() {
          user_onboarding.updateProgressDetails();
          user_onboarding.getOnboardingTemplate();
        }
      });
  },

  saveEmailSetup: function(saveBtn){
    var isEsmOnboarding = user_onboarding.is_ws_onboarding;
    jQuery("#hidden_to_email").val(jQuery(".custom_mailbox_main #reply_to_id").val());
    var custom_mailbox_selector = ".ws-custom-mailbox"
    var formJson = jQuery(custom_mailbox_selector + " #newEmailConfigForm").serialize();
    var $sampleEmailBox = jQuery('.sample-email-box');
    var validateReqData = {
      url: saveBtn.data("validateUrl"),
      type: 'POST',
      data: formJson
    };
    user_onboarding.ajaxRequest(validateReqData).then(function(data){
      if(data.success) {
        jQuery(".custom_mailbox_container #incoming_mailbox_settings .oauth-container #email_config_imap_mailbox_attributes_user_name").val(data.imap_user_name);
        jQuery(".custom_mailbox_container #outgoing_mailbox_settings .oauth-container #email_config_smtp_mailbox_attributes_user_name").val(data.smtp_user_name);
        formJson = jQuery(custom_mailbox_selector + " #newEmailConfigForm").serialize();
        var loaderWrapper = jQuery("#customMailUpdate, #custom-mail-update");
        var saveReqData = {
          type: "POST",
          url: saveBtn.data("saveUrl"),
          data: formJson
        };
        user_onboarding.ajaxRequest(saveReqData).then(function(resp){
          if(resp.status) {
            var completedItem = user_onboarding.is_ws_onboarding ? "ws_setup_email" : "setup_email";
            itemValue = jQuery('#reply_to_id').val();
              privateApiAjax({
                type: "POST",
                dataType: 'JSON',
                url: ONBOARDING_AJAX_URLS.get_started_steps_progress_status,
                data: ItilUtil.jsonStringifyWrapper({ completed_item: completedItem, item_value: itemValue}),
                success: function(resp) {
                  user_onboarding.updateProgressDetails();
                  loaderWrapper.removeClass("loading");
                  user_onboarding.showFlashMsg(I18n.t("js_translations.user_onboarding.custom_mail_success"));
                  jQuery('.custom_other_mailbox_footer').removeClass('ws-team-inbox-show').addClass('hide');
                  jQuery('.custom_mailbox_footer').hide();
                  jQuery('.ws_custom_mailbox_header').hide();
                  $sampleEmailBox.show();
                  if( saveBtn.attr('id') != 'custom-mail-update' ) {
                      $sampleEmailBox.addClass('auth-email-sample');
                  }
                  jQuery('.sample-email-template .sample-email-info .reply-email').text(itemValue);
                }
              });            
          } else {
            loaderWrapper.removeClass("loading");
            user_onboarding.showFlashMsg(I18n.t("js_translations.user_onboarding.custom_mail_error"));
          }
        }).catch(function(){
          loaderWrapper.removeClass("loading");
          user_onboarding.showFlashMsg(I18n.t("js_translations.user_onboarding.custom_mail_error"));
        });
      } else  {
        loaderWrapper.removeClass("loading");
        user_onboarding.showFlashMsg(data.msg);
      }
    }).catch(function(){
      loaderWrapper.removeClass("loading");
    });
  },

  UpdateTrackYourTicketsProgress: function(){
    jQuery('#take-me-to-tickets').click(function(event) {
      privateApiAjax({
        type: "POST",
        dataType: 'JSON',
        url: ONBOARDING_AJAX_URLS.get_started_steps_progress_status,
        data: ItilUtil.jsonStringifyWrapper({"completed_item": "track_your_tickets"}),
        success: function() {
          user_onboarding.updateProgressDetails();
        }
      });
      jQuery('label.track_your_tickets').click();
    });
  },

  ajaxRequest: function(options) {
    var jsonAjax = {
      type: 'GET'
    }

    for(var opt in options) {
      jsonAjax[opt] = options[opt];
    }

    if(jsonAjax.headers && !jsonAjax.headers['Content-Type']) {
      jsonAjax.headers['Content-Type'] = 'application/json';
    }

    return new Promise(function(resolve, reject){
      if(!navigator.onLine) {
        reject({errorCode: "no_internet"});
      } else {
        jsonAjax.success = function(data) {
          resolve(data);
        };
        jsonAjax.error = function(err,err2,err3) {
          console.log(err);
          reject(err);
        };

        jQuery.ajax(jsonAjax);
      }
    });
  },

  showFlashMsg: function(text, category) {
    category = category || "other";
    jQuery("#noticeajax_onboarding").html(text);
    jQuery("#noticeajax_onboarding").slideDown();
    jQuery(".onboarding-container").scrollTop(0);
    if(category === "canned-response"){
      ItilUtil.highlightCannedResponsePlaceholders();
    }
    setTimeout(function(){
      jQuery("#noticeajax_onboarding").slideUp();
    }, 5000);
  },

  handleRequesterLicenseAddition: function(templateType, availableLicenses, businessAgentAddon) {
    var selectedRequestersAsAdmins = workspaceUtils.handleLicenseAddition(templateType, jQuery('#workspace_input_field').select2('data'), availableLicenses, businessAgentAddon);
    jQuery('#requester-addition-info1').toggleClass('hide', selectedRequestersAsAdmins.length == 0);
  },

	hideDoLaterButton: function(stepName) {
		if(jQuery('.onboarding-left-nav label.'+stepName).hasClass('completed')) {
			jQuery('.onboarding-container .do-later').addClass('hide');
		}
	}
});

var SetupEmail = ProtoClass.create({
  init: function() {
    var isEsmOnboarding = user_onboarding.is_ws_onboarding;
    jQuery(".started-items label").removeClass("active");
    jQuery(".started-items label.setup_email").addClass("active");
    jQuery(".ws-started-items label.ws_setup_email").addClass("active");
    var email_domain = jQuery("#reply_email_domain").val();
    var submit_btn = jQuery("#email_config_submit");
    var reply_email = jQuery("#hidden_reply_email").val();

    //update hidden reply email value on change
    jQuery("#reply_email").on("change keyup", function() {
      var current_email = jQuery(this).val();
      jQuery("#hidden_reply_email").val(current_email + email_domain);
      current_email == "" ? submit_btn.addClass('disabled') : submit_btn.removeClass('disabled');

      reply_email = jQuery("#hidden_reply_email").val();
    });

    //Completion logic upon returning to the email step
    jQuery("#email-continue-btn").on("click", function() {
      if(user_onboarding.is_ws_onboarding){
          user_onboarding.getOnboardingTemplate();
        }else{
          jQuery('label.track_your_tickets').click();
        }
    });

    //Open custom mailbox configuration
    jQuery("#existingEmail").on("click", function(e, type) {
      var emailEle = jQuery(this);
      emailEle.addClass("loading");
      var reqData = {
        url: emailEle.data("url"),
      }
      user_onboarding.ajaxRequest(reqData).then(function(response){
        emailEle.removeClass("loading");
        if(isEsmOnboarding){
            jQuery('.ws-custom-mailbox').html(response).slideDown();
            jQuery('.ws-custom_mailbox_footer').hide();
        }
        else {
            jQuery('.custom-mailbox').html(response).slideDown();
            jQuery('.custom_mailbox_footer').addClass('visible');
        }
        jQuery('.setup-email-body').slideUp();
        if(type){
            if(isEsmOnboarding) {
                jQuery('#EmailProviderLogo').find('#'+type).show().siblings('.ws-domain-icon').hide();
                if(type === 'other') {
                    jQuery('#EmailProviderList').hide();
                    jQuery('.custom_other_mailbox_footer').removeClass('hide').addClass('ws-team-inbox-show');
                    email_config.handleOauth(type, isEsmOnboarding);
                } else {
                    jQuery('#EmailProviderList').find('#'+type).show().siblings('.domain-icon').hide();
                }
            } else {
                jQuery('#EmailProviderList').find('#'+type).show().siblings('.domain-icon').hide();
            }
        }
      }).catch(function(){
        emailEle.removeClass("loading");
      });
    });

    //Saving  default email config
    jQuery("#email_config_submit").on("click", function() {
      submit_btn.addClass("loading");
      submit_btn.val(I18n.translate("js_translations.employee_onboarding.saving"));
      if(user_onboarding.validEmail(reply_email)) {
        var itemValue = null;
        completedItem = user_onboarding.is_ws_onboarding ? "ws_setup_email" : "setup_email";
        if(isEsmOnboarding){
          itemValue = reply_email;
        }
          privateApiAjax({
            type: "POST",
            dataType: 'JSON',
            url: ONBOARDING_AJAX_URLS.get_started_steps_progress_status,
            data: ItilUtil.jsonStringifyWrapper({"completed_item": completedItem, "item_value": itemValue}),
            success: function(resp) {
              handleSetupEmailCompletion(resp);
              user_onboarding.updateProgressDetails();
              if (isEsmOnboarding) {
                jQuery('.ws-custom_mailbox_footer').hide();
                jQuery('.setup-email-body').hide();
                jQuery('.sample-email-box').show().removeClass('auth-email-sample');
                jQuery('.sample-email-template .sample-email-info .reply-email').text(reply_email);
              }else{
                user_onboarding.getOnboardingTemplate();
              }
            }
          });
      } else {
        user_onboarding.showFlashMsg(I18n.t("js_translations.user_onboarding.enter_valid_email"));
        submit_btn.val(I18n.translate("js_translations.employee_onboarding.save"));
        submit_btn.removeClass("loading");
      }
    });

		function handleSetupEmailCompletion(resp) {
			var url = jQuery("#email_config_submit").data("test-url");
			if(resp !== null && resp.status){
				reqData = {
					type: "PUT",
					cache: false,
					url: url,
					data : {"email_config[reply_email]" : reply_email, "email_config[to_email]" : reply_email },
				};
				user_onboarding.ajaxRequest(reqData).then(function(resp){
					if(resp.status) {
						jQuery(".setup-email-body, .setup-email-footer").fadeOut();
						jQuery(".test-email-body").fadeIn();
						submit_btn.val(I18n.translate("js_translations.user_onboarding.saved"));
					} else {
						submit_btn.val(I18n.translate("js_translations.employee_onboarding.save"));
						submit_btn.removeClass("loading");
						user_onboarding.noticeajax_onboarding(I18n.translate("js_translations.user_onboarding.default_mail_error"))
					}
				}).catch(function(e){
					user_onboarding.showFlashMsg(I18n.t("js_translations.user_onboarding.enter_valid_email"));
					submit_btn.val(I18n.translate("js_translations.employee_onboarding.save"));
					submit_btn.removeClass("loading");
				});
			}else{
				user_onboarding.showFlashMsg(I18n.translate("js_translations.user_onboarding.default_mail_error"))
				submit_btn.val(I18n.translate("js_translations.employee_onboarding.save"));
				submit_btn.removeClass("loading");
			}
		}

    //Sending test email
    jQuery("#test-email-btn, #ws-test-email-btn").on("click", function() {
      var testBtn = jQuery(this);
      testBtn.addClass("loading");
      testBtn.val(I18n.translate("js_translations.user_onboarding.sending"));
      var provider_info = email_config.mailbox_data;
      var reqData = {
        type: "PUT",
        url: testBtn.data("test-url")
      }
      user_onboarding.ajaxRequest(reqData).then(function(data){
        if(data.email_sent) {
          jQuery("label.setup_email").addClass("completed");
          jQuery("label.setup_email").removeClass("active");
          jQuery("label.setup_email span").addClass("icon-checkmark2");
          if (isEsmOnboarding) {
            jQuery('.custom_mailbox_main').hide();
            jQuery('.sample-email-box').hide();
            jQuery('.ticket_created_footer').show().toggleClass('after-auth-margin', (provider_info !== null && provider_info.provider));
          } else {
            user_onboarding.showFlashMsg(I18n.t("js_translations.user_onboarding.test_email_success"));
            user_onboarding.increaseProgress("setup_email");
          }
        } else {
          user_onboarding.showFlashMsg(I18n.t("js_translations.user_onboarding.test_email_error"));
          testBtn.removeClass("loading");
          testBtn.val(I18n.translate("js_translations.user_onboarding.send_test_email"));
        }
      }).catch(function(){
        user_onboarding.showFlashMsg(I18n.t("js_translations.user_onboarding.test_email_error"));
        testBtn.removeClass("loading");
        testBtn.val(I18n.translate("js_translations.user_onboarding.send_test_email"));
      });
    });

    if(user_onboarding.is_ws_onboarding){
      jQuery('#take-me-to-tickets').click(function() {
        user_onboarding.getOnboardingTemplate();
      });
    } else {
      user_onboarding.UpdateTrackYourTicketsProgress();
    }

      jQuery('.choose-email div[data-email]').on('click', function () {
          jQuery("#existingEmail").trigger('click', jQuery(this).data('email'));
      });
      user_onboarding.hideDoLaterButton(isEsmOnboarding ? 'ws_setup_email' : 'setup_email');

    primaryWorkspaceInfo();
  }
});

var WsInviteTeam = ProtoClass.create({
  init: function(args) {
    jQuery(".started-items label").removeClass("active");
    jQuery(".started-items label.invite_team").addClass("active");
    jQuery('#agents_invite_email').attr('placeholder', I18n.t('js_translations.workspace.search_admins'));
    var onWorkspaceAdminSelect = function() {
        user_onboarding.handleRequesterLicenseAddition(args['template_name'], args['available_licenses'], args['business_agent_type_addon']);
    }
    workspaceUtils.addWorkspaceAdminsField('#workspace_input_field', onWorkspaceAdminSelect, true);
    workspaceUtils.addWorkspaceCreateBanners('', args['business_agent_type_addon'], '#requester-addition-info1');

    jQuery('input#agent_invite_submit').click(function(event) {
        var userLicenses = {};
        var userIds = [];
        jQuery('#workspace_input_field').select2('data').forEach(function(user){
            if (!user.is_agent) {
              // Todo: get from constants and add license
              userLicenses[user.id.toString()] = {
                name: user.license.id === 'business_agent' ? 'business_agent' : 'it_agent',
                occasional: user.license.id === 'occasional'
              }
            }
            userIds.push(user.id);
        });
        userRoles = (args['template_name'] == 'it' || args['bussines_function'] == 'it') ? {role_id: args['roles'][0], assignment_scope: "entire_helpdesk"} : {role_id: args['roles'][1], assignment_scope: "entire_helpdesk"}
        var formData = { workspace_id: args['current_workspace_display_id'], user_ids: userIds, user_licenses: userLicenses ,api_agent: { workspace_id: args['current_workspace_display_id'], member_of: [], observer_of: [], roles: [userRoles] } };
        privateApiAjax({
            url: API_V2_PATH + "/agents/map_groups_and_roles_workspace_bulk_update",
            type: 'PUT',
            data: ItilUtil.jsonStringifyWrapper(formData),
            contentType: "application/json",
            dataType: 'json',
            success: function(result) {
               user_onboarding.increaseProgress('invite_team');
            }
        })
    });
    user_onboarding.hideDoLaterButton('invite_team');
    }
});

function errorMsg(element , msg) {
  var elementId = jQuery(element).attr('id');
  var labelId = elementId + '-error';
  jQuery(element).addClass('error').parent().append('<label class="error"></label>').find('label.error').attr('id', labelId).attr('for', elementId).text(msg)
}

var CustomMailbox = ProtoClass.create({
  init: function() {
    //Back to Default mailbox
    jQuery(".custom_mailbox_footer .back, .ws_custom_mailbox_header .ws-back, .custom_other_mailbox_footer .back").on("click", function() {
      if(user_onboarding.is_ws_onboarding) {
        jQuery('.sample-email-box').hide();
        jQuery('.ws-custom-mailbox').slideUp();
        jQuery('.ws_custom_mailbox_header').removeClass('visible');
        jQuery('.ws-custom_mailbox_footer').show();
        jQuery('.custom_other_mailbox_footer').removeClass('ws-team-inbox-show').addClass('hide');
      }
      jQuery(".custom-mailbox").slideUp();
      jQuery(".setup-email-body").slideDown();
      jQuery(".custom_mailbox_footer").removeClass("visible");
    });

    jQuery(".custom_mailbox_main input[name*='email_config[imap_mailbox_attributes][_destroy]']").on("change", function(ev){
      email_config.mailbox_class_name = ".custom_mailbox_main";
      var oauth_element = jQuery(email_config.getElementQueryData(" .domain-icon.disabled"));
      if(oauth_element.length > 0 && oauth_element.attr("id") != "other"){
        email_config.initiateOauth(oauth_element[0]);
      }
      email_config.hideIncomingMailBoxSettings();
      if(jQuery(".custom_mailbox_main #EnableOutgoing").is(":checked")){
        jQuery(".custom_mailbox_main #deleteFromServer").hide();
      }else{
        jQuery(".custom_mailbox_main #deleteFromServer").show();
      }
    });

    //Custom mailbox save
    jQuery("#customMailUpdate, #custom-mail-update").on("click", function(ev) {
      var saveBtn = jQuery(this);
      jQuery(".custom-mailbox input.error").removeClass("error");
      jQuery(this).addClass("loading");
      ev.preventDefault();
      var continue_flag = true,
      scrollToTop = false;

      // Error handling with label message for Custom mailbox 'Other' email setup
      jQuery(".custom_mailbox_container #OtherMailbox .control-group .input-prepend input , .custom_mailbox_container #reply_to_id").on("keyup change", function(){
        var elementId = jQuery(this).attr('id');
        var inputLength = jQuery(this).val().trim().length
        var replyId = "reply_to_id"
        var attributesPort = elementId == 'email_config_smtp_mailbox_attributes_port' || elementId == 'email_config_imap_mailbox_attributes_port'
        jQuery(this).removeClass('error').parent().find('label').remove();

        // if input is empty and same error does not exist for this input, error will be shown
        if(inputLength == 0) {
          continue_flag = false;
          if (jQuery(this).parent().find('label').length == 0) {
            errorMsg(this , I18n.t('js_translations.validator.required'))
          }
        }
        else {
        // if email validation fails the error message in label will be shown
          if (elementId == replyId && !user_onboarding.validEmail(jQuery('.custom_mailbox_container #' + replyId).val())) {
            continue_flag = false;
            errorMsg(this , I18n.t('js_translations.validation.email'))
          }
          // if input text contains alphabets or symbols in port instead of only numbers the error message in label will be shown
          else if (attributesPort && !Number(jQuery(this).val())) {
            continue_flag = false;
            errorMsg(this , I18n.t('js_translations.validation.number'))
          }
        }
      })
      jQuery(".custom_mailbox_container #OtherMailbox .control-group .input-prepend input").trigger('change');

      if(jQuery(".custom_mailbox_container #reply_to_id").val() == "" || !user_onboarding.validEmail(jQuery(".custom_mailbox_container #reply_to_id").val())) {
        continue_flag = false;
        var reply_to_id = jQuery(".custom_mailbox_container #reply_to_id");
        jQuery(reply_to_id).addClass("error");
        if(reply_to_id.val().trim().length == 0) {
          if (jQuery(reply_to_id).parent().find('label').length == 0) {
            errorMsg(reply_to_id , I18n.t('js_translations.validator.required'))
          }
        }
      }
      if(!(jQuery('.custom_mailbox_container #imap_oauth').val() === 'true')) {
        //Imap Mailbox validation
        if(jQuery(".custom_mailbox_container input[name='email_config[imap_mailbox_attributes][_destroy]']:checked").val() == "0") { //Imap also
          if(jQuery(".custom_mailbox_container #email_config_imap_mailbox_attributes_server_name").val().trim().length == 0) {
            continue_flag = false;
            jQuery(".custom_mailbox_container #email_config_imap_mailbox_attributes_server_name").addClass("error");
          }

          if(jQuery(".custom_mailbox_container #email_config_imap_mailbox_attributes_port").val().trim().length == 0) {
            continue_flag = false;
            jQuery(".custom_mailbox_container #email_config_imap_mailbox_attributes_port").addClass("error");
          }

          if(jQuery(".custom_mailbox_container #user_name").val().trim().length == 0) {
            continue_flag = false;
            jQuery(".custom_mailbox_container #user_name").addClass("error");
          }

          if(jQuery(".custom_mailbox_container #email_config_imap_mailbox_attributes_password").val().trim().length == 0) {
            continue_flag = false;
            jQuery(".custom_mailbox_container #email_config_imap_mailbox_attributes_password").addClass("error");
          }
        }
        
        if(!continue_flag) {
          scrollToTop = true;
        }
      }
      if(!(jQuery('.custom_mailbox_container #smtp_oauth').val() === 'true')) {
        //Smtp Mailbox validation
        if(jQuery(".custom_mailbox_container #email_config_smtp_mailbox_attributes_server_name").val().trim().length == 0) {
          continue_flag = false;
          jQuery(".custom_mailbox_container #email_config_smtp_mailbox_attributes_server_name").addClass("error");
        }

        if(jQuery(".custom_mailbox_container #email_config_smtp_mailbox_attributes_port").val().trim().length == 0) {
          continue_flag = false;
          jQuery(".custom_mailbox_container #email_config_smtp_mailbox_attributes_port").addClass("error");
        }

        if(jQuery(".custom_mailbox_container #email_config_smtp_mailbox_attributes_user_name").val().trim().length == 0) {
          continue_flag = false;
          jQuery(".custom_mailbox_container #email_config_smtp_mailbox_attributes_user_name").addClass("error");
        }

        if(jQuery(".custom_mailbox_container #email_config_smtp_mailbox_attributes_password").val().trim().length == 0) {
          continue_flag = false;
          jQuery(".custom_mailbox_container #email_config_smtp_mailbox_attributes_password").addClass("error");
        }
      }

      if(continue_flag) {
          user_onboarding.saveEmailSetup(saveBtn);
      } else {
        if(scrollToTop) {
          jQuery(".custom_mailbox_container").scrollTop(0);
        }
        jQuery(this).removeClass("loading");
      }
    });

    jQuery(".custom_mailbox_container #reply_to_id").on("keyup change", function() {
      email = jQuery(".custom_mailbox_container #reply_to_id").val();
      jQuery(".custom_mailbox_container .input-container #user_name").data("changed") ? "" : jQuery(".custom_mailbox_container .input-container #user_name").val(email).removeClass("error").parent().find('label').remove();
      jQuery(".custom_mailbox_container .input-container #email_config_smtp_mailbox_attributes_user_name").data("changed") ? "" : jQuery(".custom_mailbox_container .input-container #email_config_smtp_mailbox_attributes_user_name").val(email).removeClass("error").parent().find('label').remove();
    });
    jQuery(".custom_mailbox_container .input-container #user_name, .custom_mailbox_container .input-container #email_config_smtp_mailbox_attributes_user_name").on("change keyup", function() {
      jQuery(this).data("changed", true);
    });

    jQuery("input").on("click", function() {
      jQuery(this).hasClass("error") ? jQuery(this).removeClass("error") : '';
    });

    //check oauth redirection enabled 
    var oauthEnabled = ItilUtil.sessionStorage.get('gs_ec_oauth_enabled');
    var loaderWrapper = jQuery("#customMailUpdate, #custom-mail-update");
    if(oauthEnabled != null && oauthEnabled){
      //admin email config page redirection scenario 
      var mailbox_data = ItilUtil.sessionStorage.get("gs_ec_oauth_info");
      if(mailbox_data != null){
          email_config.mailbox_data = mailbox_data;
          sessionStorage.removeItem("gs_ec_oauth_info");
      }
      email_config.handleOAUTHRedirection(email_config.mailbox_data, ".custom_mailbox_main");
      //Removing storage value
      sessionStorage.removeItem("gs_ec_oauth_enabled");
    }

    //Disable update button 
    if(jQuery(".custom_mailbox_main .domain-icon.disabled").length){
      loaderWrapper.removeClass("disabled");
    }else{
      loaderWrapper.addClass("disabled");
    }
  }
});

function primaryWorkspaceInfo() {
  if(user_onboarding.show_primary_ws_banner){
    jQuery("#primary-ws-save-info").removeClass('hide').fsBanner({
      content: I18n.t("js_translations.workspace.saved_to_primary_workspace"),
      type: 'info',
      canClose: false
    });
  }
}

var CreateWorkspace = ProtoClass.create({
  init: function() {
    jQuery(".started-items label").removeClass("active");
    jQuery(".started-items label.create_workspace").addClass("active");
  }
});

var SetupHrService = ProtoClass.create({
  init: function() {
    addingActiveClass("label.ws_service_catalog", "ws_service_catalog")
  }
});

var SetupTicketForm = ProtoClass.create({
  init: function() {
    addingActiveClass("label.ticket_form_manager", "ticket_form_manager")
  }
});

var AutomateWorkflows = ProtoClass.create({
  init: function() {
    addingActiveClass("label.automate_workflow", "automate_workflow")
  }
});

var PublishWorkspace = ProtoClass.create({
  init: function() {
    addingActiveClass("label.publish_workspace", "publish_workspace")
  }
});

var KnowledgeBase = ProtoClass.create({
  init: function() {
    addingActiveClass("label.knowledge_base", "knowledge_base")
  }
});

var trackYourTickets = ProtoClass.create({
  init: function() {
    addingActiveClass("label.track_your_tickets", "track_your_tickets")
    if(user_onboarding.allStepsCompleted){
      jQuery('.ws-title').hide();
      jQuery('#congratulation-step.ws-title').show();
    }
    jQuery('.track-your-tickets .edit-btn').on('click', function () {
      var goToStep = jQuery(this).attr('name');
      localStorage.setItem("redirected_from_track_tickets", "true");
      jQuery('.started-items .'+goToStep).click();
    });
    jQuery('.track-your-tickets .copy-btn').click(function(event) {
      var selectText = jQuery('.email-helpdesk-input').html();
      jQuery('.track-your-tickets #message-textarea').removeClass('hide').val(selectText).select();
      try {
          var successful = document.execCommand('copy');
          jQuery('.track-your-tickets .copy-btn .tooltiptext').text(I18n.t('js_translations.common.copy'));
          jQuery(this).find('.tooltiptext').text(I18n.t('js_translations.common.copied'));
          jQuery('.track-your-tickets #message-textarea').addClass('hide')
      } catch (err) {
          console.log('Oops, unable to copy');
      }
      return false;
    });
  }
});

var PublishWorkspaceV2 = ProtoClass.create({
  init: function(options) {
    addingActiveClass('label.publish_workspace_insetup_v2', 'publish_workspace_insetup_v2');
    jQuery('.onboarding_v2 #publish_workspace_btn').attr('disabled', true);
    jQuery('.onboarding_v2').on('change', '#publish_confirmation', function() {
      var publishConfirmation = jQuery('#publish_confirmation').prop('checked');
      jQuery('.onboarding_v2 #publish_workspace_btn').attr('disabled', !publishConfirmation);
    });
    jQuery('#publish_workspace_btn').on('click', function() {
      var publishSolutionArticles = jQuery('#publish_solution_articles').prop('checked');
      var publishServiceItems = jQuery('#publish_service_items').prop('checked');
      privateApiAjax({
        type: 'PUT',
        url: API_V2_PATH + '/workspaces/' + options.current_workspace_id,
        contentType: "application/json",
        data: ItilUtil.protoJSONStringify({
          "workspace": {
            "state": "active"
          },
          "meta": {
            "publish_solution_articles": publishSolutionArticles,
            "publish_service_items": publishServiceItems
          }
        }),
        success: function() {
          jQuery('#userOnboardingModal').modal('hide');
          localStorage.setItem('show_ws_completion_banner', true);
          window.location.href = '/ws/' + options.current_workspace_id + '/admin/home';
        },
        error: function(data) {
          err_msg = JSON.parse(data.responseText).message.error_msg;
          toastr.error(err_msg);
        }
      });
    });
  }
});

function addingActiveClass(className, setup_item){
  jQuery(".started-items label").removeClass("active");
  jQuery(`.started-items ${className}`).addClass("active");
  jQuery("#takemethere").on("click", function() {
    user_onboarding.increaseProgress(setup_item);
  });
  user_onboarding.hideDoLaterButton(setup_item);
}
