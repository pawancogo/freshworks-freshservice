!function( $ ) {

	$(function () {
		if(jQuery.browser.msie) jQuery("#feedback-widget-container").addClass("ie")
		
		$("select").select2();
		
		var $ticket_desc = $("#helpdesk_ticket_ticket_body_attributes_description_html"),
			proxy_placeholders = jQuery(".form-placeholder").find("input[type=text], textarea");

		jQuery.each(proxy_placeholders, function(i, item){
			var $item = jQuery(item);
			if($item.hasClass("name_field")) return;
			$item.attr("placeholder", "");
			$item.data("placeholder-proxy", $item.parents(".control-group").find(".control-label"))
			$item.data("placeholder-proxy").attr("for", $item.attr("id"))
			$item.data("placeholder-proxy").toggle(!$item.val());

			$item.on("keydown paste change", function(ev){
				var $item = jQuery(this);
				setTimeout(function() {
			        $item.data("placeholder-proxy").toggle(!$item.val());
			    }, 0);
			})
		})

		jQuery.extend(jQuery.validator.messages, {
			required: I18n.t('js_translations.validator.required'),
			email: I18n.t('js_translations.custom_validators_js_plugin.invalid_email')
		});

		$ticket_desc.redactor({
			convertDivs: false, 
			autoresize: false, 
			mobile: false,
			buttons:['bold','italic','underline','|','unorderedlist', 'orderedlist', 'outdent','indent', '|','fontcolor', 'backcolor', '|' ,'link'],
			keyupCallback: function(e){
				var $item = $ticket_desc;
				setTimeout(function() {
			        $item.data("placeholder-proxy").toggle(!jQuery(".redactor_editor").text().trim());
			    }, 0);
			}
		});

		if(inMobile()){
			$(".form-widget").addClass("form-mobile");
			$("#helpdesk_ticket_ticket_body_attributes_description_html").removeClass("required_redactor").addClass("required");
		}
		
		var $placeholder_proxy = $ticket_desc.data("placeholder-proxy")

		if($placeholder_proxy != undefined)
			$placeholder_proxy.toggle(!jQuery(".redactor_editor").text().trim());
		

 		jQuery("#fd_feedback_widget").validate({
			highlight: function(element, errorClass) {
				// Applying bootstraps error class on the container of the error element
				$(element).parents(".control-group").addClass(errorClass+"-group");
			},
			unhighlight: function(element, errorClass) {
				// Don't un highlight if datepair time_input field has errors.
				if ($(element).hasClass("datepair") && $(element).siblings(".time_input").data("is-valid-time") === false) {
					return;
				}
				// Removed bootstraps error class from the container of the error element
				$(element).parents(".control-group").removeClass(errorClass+"-group");
			},
			errorPlacement: function(error, element) {
				if(element.hasClass("datepair") || element.prop("type") == "checkbox") {
					var errorLabel = element.parent().parent().find(".error").not("input");
					// if time input field has errors then don't remove the error label
					var isValidTime = element.data("is-valid-time") === true || element.siblings(".time_input").data("is-valid-time") === true;
		            if(errorLabel.length > 0 && isValidTime) {
						errorLabel.remove();
		            }
					if (error.text()) element.parent().siblings(".error").remove();
		            error.insertAfter(element.parent());
		        } else {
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
				$("#helpdesk_ticket_submit").button("loading");
				jQuery(form).find("input[type='file'][id*='_file']").prop("disabled", true);

				if (screenshot_flag==0) { 			
					var img = img_data.replace("data:image/png;base64,","");
					var time = new Date();
					var name = String(time);		
					name = "Screen Shot_" + name ;
					name = name.replace(/:/g,"-");
					postscreenshot("data",img);
					postscreenshot("name",name);
				}

	  	    	// For all other form it will be a direct page submission			  	
	  	    	form.submit()
			}
 		});

	 	// USED in ticket form		    
		// Checking if the email is already present in the system
    	// If email is new requester then a "name" field will be shown to the user as an optional input in the request form
	    $("#helpdesk_ticket_email").focusout(function(){	    	
	    	var $this = $(this),
				ticket_email = $this.val(),
				email_path = $this.data("checkEmailPath"),
				toggle_name = function(enable){
					var _name_div = $("#name_field").find("input")
										.attr("disabled", !enable).parent()
					if(enable){
						_name_div.slideDown()
						if($("input[name='helpdesk_ticket[name]']").data('userName')){
							jQuery("input[name='helpdesk_ticket[name]']").val($("input[name='helpdesk_ticket[name]']").data('userName'));
						}
					}
					else{
						_name_div.slideUp()
					}
				}

			if(email_path == "") return

			if(ticket_email.isValidEmail()){
				$this.addClass("loading-right")
				$.ajax({ url: email_path+"?v="+ticket_email,
				  	success: function(data){
				  		toggle_name(!data.user_exists)
				  		$this.removeClass("loading-right")
				  		if(jQuery('#helpdesk_ticket_department_id').get(0)){
					  		var department_list = data.user_departments
					  		var dept_drop_down =$('#helpdesk_ticket_department_id').get(0);
					  		dept_drop_down.options.length = 0;
					  		if(!$.isEmptyObject(department_list))
					  		{
						  		$('#helpdesk_ticket_department_id').removeAttr("disabled");
						  		$('.department-label, #helpdesk_ticket_department_id').addClass("required");
						  		$('#helpdesk_ticket_department_id').empty();
					  			
						  		for(var dept in department_list){
						  			dept_drop_down.options[dept_drop_down.options.length] = new Option(department_list[dept], dept);
						  		}
						  	}
						  	else
						  	{
						  		$('#helpdesk_ticket_department_id').attr("disabled","disabled");
						  		$('.department-label, #helpdesk_ticket_department_id').removeClass("required");
	 	 					}
							$this.removeClass("loading-right")
						}
					}
				})
			} 
			else{
				toggle_name(false)
				$this.removeClass("loading-right")
			}
		})

	 	jQuery("#freshwidget-submit-frame").bind("load", function() {
	 		if(jQuery("#freshwidget-submit-frame").contents().find("#ui-widget-container").length != 0) {
	 			jQuery("#ui-widget-container").hide();
		 		jQuery("#ui-thanks-container").html(jQuery("#freshwidget-submit-frame").contents().find("#ui-widget-container").html());
		 		jQuery("#ui-thanks-container").show();
		 	}
	 	});	 		
		

		jQuery('#takescreen-btn a').bind("click", function(ev){
			console.log("Image loaded");
			ev.preventDefault();

			screenshot_flag=0;
			jQuery('#takescreen-btn').hide();
			jQuery('#screenshot-wrap').show();
			
			if(!jQuery.browser.msie && !jQuery.browser.opera)
				jQuery('.flash').show();
		});
	});
     
    $('.datepair').livequery(function(){
        var DATEPICKER_FORMAT = 'yy-mm-dd';
        $('.date').each(function(){
        	DATEPICKER_FORMAT = $(this).data("dateformat") || DATEPICKER_FORMAT;
           var $this = $(this),
            calendarOptions = {
        	 	'dateFormat': DATEPICKER_FORMAT,
        	 	'autoclose': true,
        	 	'prevText': "",
        	 	'nextText': ""
        	};
           if(!$this.hasClass("itil_default_date")){
           		calendarOptions.yearRange = "1900:+10";
           		calendarOptions.afterShow = function(ele, inst) {
            		$(inst.dpDiv).find("select.ui-datepicker-month, select.ui-datepicker-year").select2({
                   formatNoMatches: function() {
                       return I18n.t('js_translations.select2.no_matches');
                   }
            		});
            	};
         	}
         	$this.datepicker(calendarOptions);

          if ($this.hasClass('start') || $this.hasClass('end')) {
            $this.on('changeDate change', doDatepair);
          }
        $this.attr('readonly',true);
        });
       $('.time').each(function() {
        var $this = $(this);

        $this.timepicker();

        if ($this.hasClass('start') || $this.hasClass('end')) {
          $this.on('changeTime change', doDatepair);
        }

        if ($this.hasClass('end')) {
          $this.on('focus', function(){$('.ui-timepicker-with-duration').scrollTop(0);});
        }

      });

		$('.time_input').each(function() {
			$(this).timepickerinput();
		})
    });

  	$('.datepair').live('change', function(){
  		var elm = $(this);
		elm.blur();
		if(elm.val()!='' || elm.siblings('input').val()!=''){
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

}(window.jQuery);

var screenshot_flag=1;	

jQuery(window).bind("message", function(e) {
    var data = e.originalEvent.data; 
    loadCanvas(data);
});	

function remove_screenshot(){
	screenshot_flag=1;
	jQuery('.flash').hide();
	jQuery('#screenshot-wrap').hide();
	jQuery('#takescreen-btn').show();
}

function postscreenshot(name,value){
	var fileref = document.createElement("input");
	fileref.setAttribute("type","hidden");
	fileref.setAttribute("name","screenshot["+name+"]");
	fileref.setAttribute("value", value);
	fileref.setAttribute("id", "uploadscreenshot");
	document.getElementById("fd_feedback_widget").appendChild(fileref);
}	

function loadCanvas(dataURL) {
    var canvas = document.getElementById("f-screenshot");
    var context = canvas.getContext("2d");
    // load image from data url
    var imageObj = new Image();
	    imageObj.onload = function() {
	    context.drawImage(this, 0, 0 , 300 , 220);
    };
    imageObj.src = dataURL;
    img_data = dataURL;
	//console.log("Screenshot");
    // onchecked();
}

// Additional util methods for support helpdesk
// Extending the string protoype to check if the entered string is a valid email or not
String.prototype.isValidEmail = function(){
    return (/^((([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+(\.([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+)*)|((\x22)((((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(([\x01-\x08\x0b\x0c\x0e-\x1f\x7f]|\x21|[\x23-\x5b]|[\x5d-\x7e]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(\\([\x01-\x09\x0b\x0c\x0d-\x7f]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF]))))*(((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(\x22)))@((([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.)+(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.?$/i).test(this)
}

String.prototype.trim = function(){
    return this.replace(/^\s+|\s+$/g, '')
}