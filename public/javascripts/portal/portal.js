/*
 * @author venom
 * Portal common page scripts
 */

!function( $ ) {

	if (!!navigator.userAgent.match(/^(?=.*\bTrident\b)(?=.*\brv\b).*$/)){
	  $.browser = { msie: true, version: "11" };
	}

	if($.browser.msie) $("body").addClass("ie")

	$(function () {

		"use strict"
		
		// Attaching dom ready events
		$(document).ready(function(){
			$('[rel=remote]').trigger('afterShow');
		})

		// Preventing default click & event handlers for disabled or active links
		$(".pagination, .dropdown-menu") 
			.find(".disabled a, .active a")
			.on("click", function(ev){
				ev.preventDefault()
				ev.stopImmediatePropagation()
			})

        // Remote ajax for links
        $(document).on("click", ".a-link[data-remote], a[data-remote]", function(ev){
			ev.preventDefault()

			if($(this).data('ignore-portal') == true)
				return 
			var _o_data = $(this).data(),
				_self = $(this),
				_post_data = { 
					"_method" : $(this).data("method") || "get"
				}

			var ml_jwt_token = jQuery('#ml_jwt_token');
			if(ml_jwt_token.length != 0){
				_post_data['jwt'] = ml_jwt_token.val();
			}

			if(_o_data.confirm && !confirm(_o_data.confirm)) return

			if(!_o_data.loadonce){
				// Setting the submit button to a loading state
				$(this).button("loading")

				// A data-loading-box will show a loading box in the specified container
				$(_o_data.loadingBox||"").html("<div class='loading loading-box'></div>")

				$.ajax({
					type: _o_data.type || 'POST',
					url: this.href || _o_data.href,
					data: _post_data,
					dataType: _o_data.responseType || "html",
					success: function(data){		
						$(_o_data.showDom||"").show()
						$(_o_data.hideDom||"").hide()
						$(_o_data.toggleDom||"").toggle()
						$(_o_data.update||"").html(_o_data.updateWithMessage || data)	

						// Executing any unique dom related callback
						if(_o_data.callback != undefined)
							window[_o_data.callback](data)

						// Resetting the submit button to its default state
						_self.button("reset")
						_self.html(_self.hasClass("active") ? 
										_o_data.buttonActiveLabel : _o_data.buttonInactiveLabel)

						var ml_jwt_token = jQuery('#ml_jwt_token');
						if(ml_jwt_token.length != 0){
							jQuery('#feedback_message_4, [for="feedback_message_4"]').remove();
						}
					}
				})
			}else{
				$(_o_data.showDom||"").show()
				$(_o_data.hideDom||"").hide()
			}
		})
        // Data api for rails button submit with method passing
        $(document).on("click", "button[data-method]", function(ev){
			ev.preventDefault()
			if($(this).data("remote")) return

			// jquery_ujs is included in portal_head - confirm alert box is handled by that itself
			// if($(this).data("confirm") && !confirm($(this).data("confirm"))) return

			var _form = $("<form class='hide' method='post' />")
							.attr("action", this.href)
							.append("<input type='hidden' name='_method' value='"+$(this).data("method")+"' />")
							.appendTo("body");
							add_csrf_token(_form);
							_form.get(0).submit();
		})

        // Data api for onclick showing dom elements
		$(document).on("click", "a[data-show-dom], button[data-show-dom]", function(ev){
			ev.preventDefault()
			if($(this).data("remote")) return

			$($(this).data("showDom")).show()
		})

        // Data api for onclick hiding dom elements
       $(document).on("click", "a[data-hide-dom], button[data-hide-dom]", function(ev){
			ev.preventDefault()
			if($(this).data("remote")) return

			$($(this).data("hideDom")).hide()
		})

        // Data api for onclick toggle of dom elements
       $(document).on("click", "a[data-toggle-dom], button[data-toggle-dom]", function(ev){
			ev.preventDefault()
			if($(this).data("remote")) return

			if($(this).data("animated") != undefined)
				$($(this).data("toggleDom")).slideToggle()
			else	
				$($(this).data("toggleDom")).toggle()
		})

		$("[data-toggle='tooltip']").tooltip({ live: true });

        // Data api for onclick change of html text inside the dom element
        $(document).on("click", "[data-toggle-text]", function(ev){
			ev.preventDefault()
			if($(this).data("remote")) return

			var _oldText = $(this).data("toggleText"),
				_currentText = $(this).html()

			$(this)
				.data("toggleText", _currentText)
				.html(_oldText)
		})

		// Data api for onclick for show hiding a proxy input box to show inplace of a redactor or textarea
        $(document).on("click", "input[data-proxy-for], a[data-proxy-for]", function(ev){
			var proxyDom = $(this).data("proxyFor")

			// Checking if the clicked element is a link so that the 
			// proper input element can be triggered
			if(this.nodeName.toLowerCase() == 'a'){
				// !PORTALCSS REFACTOR The below call may be too expensive need to think of better way
				jQuery("input[data-proxy-for="+proxyDom+"]").trigger("click") 
				return
			}

			ev.preventDefault()			

			$(this).hide()

			// Getting if there is any textarea in the proxy div
			var _textarea = $(proxyDom)
								.show()
								.find("textarea")

            // Setting the focus to the editor if it is redactor with a pre check for undefined
			if(_textarea.getEditor()) _textarea.getEditor().focus()
		})		

        // Form validation any form append to the dom will be tested via live query and then be validated via jquery
        $("form[rel=validate]").livequery("form[rel=validate]", function(ev){
			$(this).validate({
				errorPlacement: function(error, element) {
				  if(element.prop("type") == "checkbox" || element.hasClass("datepair")) {
				  	var errorLabel = element.parent().parent().find(".error").not("input");
					// if time input field has errors then don't remove the error label
					var isValidTime = element.data("is-valid-time") === true || element.siblings(".time_input").data("is-valid-time") === true;
		            if(errorLabel.length > 0 && isValidTime) {
						errorLabel.remove();
		            }
		            if (error.text()) element.parent().siblings(".error").remove();
		            error.insertAfter(element.parent());
		          }
		          else if(element.hasClass('mandate-attachment-input')){ // for business rules attachment field
		            if(element.closest('.dropdown').length) // cloud attachments
		            	element.closest('.dropdown').after(error);
		            else
		            	error.insertAfter(element.parent());
		          }
		          else if(element.hasClass('mandate-asset-input')){
		            element.parent().find('[data-field-label="config_item_ids"]').after(error);
		          }
		          else if(element.prop('type') === "file")
          		  {
            		error.insertAfter(jQuery(".attach-wrapper"));
            		jQuery(error).addClass("attachment-error");
          		  } 
		          else{
  		            error.insertAfter(element);
  		       	  }
		        },
		        onfocusout: function( element ) {
		          if ( !element.classList.contains("datepair") && !this.checkable( element ) && ( element.name in this.submitted || !this.optional( element ) ) ) {
		            this.element( element );
		          }
		          if( $(element).parent().parent().find(".error").not("input").length > 0 && element.classList.contains("datepair") ) {
		            $(element).valid();
		          }
		          if ($(element).hasClass("time_input")) {
					  $(element).valid();
				  }
		        },
				highlight: function(element, errorClass) {
					// Applying bootstraps error class on the container of the error element
					$(element).parents('.control-group').addClass(errorClass+"-group");
				},
				unhighlight: function(element, errorClass) {
					// Don't un highlight if datepair time_input field has errors.
					if ($(element).hasClass("datepair") && $(element).siblings(".time_input").data("is-valid-time") === false) {
						return;
					}
					// Removed bootstraps error class from the container of the error element
					$(element).parents('.control-group').removeClass(errorClass+"-group");
				},
				success: function(label) {
					label.addClass("hide");
				},
				onkeyup: false,
         		focusCleanup: false,
         		focusInvalid: true,
         		ignore:"select.nested_field:has(option[value='']:only-child), .portal_url:not(:visible)",
				errorElement: "div", // Adding div as the error container to highlight it in red
				submitHandler: function(form, btn) {
					// Setting the submit button to a loading state
					$(btn).button("loading")

					// IF the form has an attribute called data-remote then it will be submitted via ajax
					if($(form).data("remote")){
				  	   	$(form).ajaxSubmit({
				  	   		success: function(response, status){
				  	   			// Resetting the submit button to its default state
				  				$(btn).button("reset")

				  				// If the form has an attribute called update it will used to update the response obtained
				  	   			$("#"+$(form).data("update")).html(response)
				  	   		}
				  	   	})
			  	    }else{
			  	    	// For all other form it will be a direct page submission			  	
			  	    	add_csrf_token(form)

			  	    	// Nullifies the form data changes flag, which is checked to prompt the user before leaving the page.
        				$(form).data('formChanged', false);

			  	    	form.submit()
			  	    }
				}
			})
		})

		$(".image-lazy-load img").unveil(200, function() {
		    $(this).on('load', function () {
		      this.style.opacity = 1;
		    });
		});
		
		// If there are some form changes that is unsaved, it prompts the user to save before leaving the page.
		$(window).on('beforeunload', function(ev){
			var form = $('.form-unsaved-changes-trigger');
			if(form.data('formChanged')) {
				ev.preventDefault();
				return customMessages.confirmNavigate;
			}
		});
		
		$('.form-unsaved-changes-trigger').on('change', function() {
			$(this).data('formChanged', true);
		});

    	// Uses the date format specified in the data attribute [date-format], else the default one 'yy-mm-dd'
		$("input.datepicker_popover").livequery("input.datepicker_popover", function() {
			var dateFormat = 'yy-mm-dd';
			if($(this).data('date-format')) {
				dateFormat = $(this).data('date-format');
			}
			$(this).datepicker({
				dateFormat: dateFormat
			});
			 if($(this).data('showImage')) {
		        $(this).datepicker('option', 'showOn', "both" );
		        $(this).datepicker('option', 'buttonText', "<span class='icon-calendar profile-cal'></span>" );
		      }
		});

		$('body').on('afterShow', '[rel=remote]', function(ev) {
			var _self = $(this);
			if(!_self.data('loaded')) {
				_self.append("<div class='loading loading-box'></div>");
				_self.load(_self.data('remoteUrl'), function(){
					_self.data('loaded', true);
					_self.trigger('remoteLoaded');
				});
			}
		});


		$(document).on('change', '.datepair', function(){
			var elm = $(this);
			if(elm.val()!='' || (elm.siblings('input').length > 0 && elm.siblings('input').val()!='')){
				elm.siblings('.clear_date_time').addClass('active');
			}
			else{
				elm.siblings('.clear_date_time').removeClass('active');
			}
		});

		// Clear Date and Time fields
		jQuery(document).on('click', '.clear_date_time', function(){
			jQuery(this).removeClass('active').siblings('input.datepair').val('');
		});

		$('body').on('change', '.date-input-field', function(){
			var elm = $(this);
			elm.siblings('.clear-date').toggleClass('active',  elm.val() !== '');
		});
		
		// Clear only Date field
		jQuery(document).on('click', '.clear-date', function(){
			jQuery(this).removeClass('active').siblings('input.date-input-field').val('');
  		});
	})
	
	var article_id = getParameterByName('id');
	var suggested_articles = jQuery('#suggested_articles');
	var isArchivedTicket = $("#ticket-sidebar-details").data("archived");

	if(article_id != undefined && suggested_articles.length == 1){
		suggested_articles.find('li[data-id="'+article_id+'"]').hide();

		suggested_articles.find('li').on('click', function(){
			window.location.href = jQuery(this).find('a').attr('href');
		});
	}

	if(isArchivedTicket) {
		PortalUtil.addArchivalBadge($(".ticket-main > .heading"));
	}

	// Daypass Consumption Modal
	function initDayPassConsumptionModal() {
		var dayPassConfigEl = jQuery('.daypass-configs');
		// When day_pass_revamp? flag is enabled
		if(dayPassConfigEl.length) {
				var redirectUrl = dayPassConfigEl.data().redirectUrl;
				var daypassNotAvailable = dayPassConfigEl.data().daypassNotAvailable;
				var showDaypassNotAvailableModal = dayPassConfigEl.data().showDaypassNotAvailableModal;
				var trialAccount = dayPassConfigEl.data().trialAccount;
				var occasionalAgentWithoutDaypass = dayPassConfigEl.data().occasionalAgentWithoutDaypass;

				if (showDaypassNotAvailableModal) {
					dayPassConfigEl.data().showDaypassNotAvailableModal = false;
					PortalUtil.initNoDayPassModal();
				} else if(redirectUrl) {
					dayPassConfigEl.data().redirectUrl = '';
					PortalUtil.showConsumeDayPassModal(redirectUrl);
				}
				jQuery('a[href="/support/view_agent_portal"]').on('click', function(e) {
					e.preventDefault();
					if(occasionalAgentWithoutDaypass) {
						if(trialAccount) {
							PortalUtil.consumeDayPass();
						} else if (daypassNotAvailable) {
							PortalUtil.initNoDayPassModal();
						} else {
							PortalUtil.showConsumeDayPassModal();
						}
					} else {
						PortalUtil.consumeDayPass();
					}
				});
		}
	}

	initDayPassConsumptionModal();

	// Check for idle session logout flag in sessionStorage and display banner
	// Only runs on portal home page
	function checkIdleLogout() {
		// Only check on portal home page
		if (typeof portal !== 'undefined' && portal.current_page_name !== 'portal_home') {
			return;
		}
		
		if(!window.sessionStorage) {
			return;
		}
		
		var logoutData = sessionStorage.getItem('idle_session_logout');
		if (logoutData) {
			var data = JSON.parse(logoutData);
			var currentTime = Date.now();
			var oneMinute = 60000; // 1 minute in milliseconds
			
			// Check if flag exists and timestamp is within 1 minute
			if (data.flag === 'true' && data.timestamp && (currentTime - data.timestamp) <= oneMinute) {
				// Get message from I18n
				var message = I18n.t('js_translations.idle_session_logout');
				
				// Construct HTML matching page_message structure from SupportController
				var alertHtml = '<div id="notice" class="alert alert-page alert-notice">' +
					'<button type="button" class="close" data-dismiss="alert">&times;</button>' +
					message +
					'</div>';
				
				// Prepend to #new-layout (where page_message is rendered)
				var $newLayout = jQuery('#new-layout');
				if ($newLayout.length) {
					$newLayout.prepend(alertHtml);
				}
			}
			// Always remove the flag after checking
			sessionStorage.removeItem('idle_session_logout');
		}
	}

	// Check idle logout on page load
	jQuery(document).ready(function() {
		checkIdleLogout();
	});

}(window.jQuery);
