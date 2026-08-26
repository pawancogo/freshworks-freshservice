(function($){
	"use strict";
    window.CustomFieldDialog  = function(options){
    	var defaults = {
			currentData: 					null,
			customPropsModal: 				'#CustomPropsModal',
			dialogContainer: 				'#CustomFieldsPropsDialog',
			customPropertiesDiv: 			'#CustomProperties',
			cancelBtn: 						'#cancel-btn',
			propsSubmitBtn: 				'#PropsSubmitBtn',
			validateOptions: 				{}
			};
    	this.options = $.extend(true, {}, defaults, options);
    	this.element = null;
    	this.instance = null;
    	this.init();
    }
    CustomFieldDialog.prototype = {
    	init: function(){
	    	$(document).on('hidden.custom-fields', '.modal', $.proxy(function(e){
				if($(e.target).attr('id') == this.options.customPropsModal.slice(1)) {
					this.closeDialog();
				}
			}, this) );
			$(document).on('click.custom-fields', this.options.cancelBtn, $.proxy(function(e) {
				this.hideDialog();
			}, this) );
			$(document).off('blur.custom-fields', 'input[name="custom-label"]').on('blur.custom-fields', 'input[name="custom-label"]', $.proxy(function(e){
				if (this.options.currentData.custom_form_type === "ticket") {
					var txtEle = jQuery('input[name="custom-label"]');
					var textEleVal = txtEle.val().trim().toLowerCase();
					if(textEleVal.startsWith("msf")) {
						txtEle.addClass("error");
						txtEle.siblings('#msf-error').remove();
						txtEle.after('<label id="msf-error" class="error" for="custom-label">'+I18n.t('js_translations.msf_prefix_message', {prefix_used: 'msf'})+'</label>');
						jQuery(this.options.propsSubmitBtn).addClass("disabled");
					} else {
						jQuery(this.options.propsSubmitBtn).removeClass("disabled");
					}
				}
			}, this) );
			$(document).on('change.custom-fields', 'input[name="custom-label"]', function(e){
                $(this).data('label-changed',true);
			});
			$(document).on('focus.custom-fields', "#nestedTextarea", function(e){
				$(this).closest(".nested-edit-container").addClass("on-focus");
			});
			$(document).on('blur.custom-fields', "#nestedTextarea", function(e){
				$(this).closest(".nested-edit-container").removeClass("on-focus");
			});
			$(document).on('change.custom-fields', 'input[name="custom-label"]', function(e){
				jQuery($(this)).attr("field-label-changed",true);
			});

			$(document).on('click.custom-fields', this.options.propsSubmitBtn, $.proxy(function(e){

				var form_valid = this.validateDefaultFields();

				if(!jQuery('#default_nested').hasClass('disabled') && !df_status && form_valid && jQuery('#default_field_type_check').length){
					jQuery("#nested_a").trigger('click');
				}

				if(this.options.currentData.default_field_type && form_valid){
					tabChangeToggleIcons();	
					$("#nested_a").data("disabled", true);		
				}
				$(".templates_rules").addClass("unsaved_changes");
				$(this.options.customPropertiesDiv).submit();
			}, this) );

			$(document).on('keypress.custom-fields', this.options.customPropertiesDiv + " input", $.proxy(function(e) {
				e.stopPropagation();
				var keyCode = e.which || e.keyCode || e.charCode;
				// To save the properties on pressing enter
				if(keyCode == 13) {
					var form_valid = this.validateDefaultFields();

					if(!jQuery('#default_nested').hasClass('disabled') && !df_status && form_valid && jQuery('#default_field_type_check').length){
						$(this.options.customPropertiesDiv).submit();
						jQuery("#nested_a").trigger('click');
					}

					$('.twipsy :visible').hide(); //tooltip fix
					e.preventDefault();
					if(this.options.currentData.default_field_type && form_valid){
						tabChangeToggleIcons();
					}

					jQuery('#PropsSubmitBtn').trigger('click');
				}
			}, this) );

			$(this.options.customPropertiesDiv).on('submit',function(){ return false; });

			this.options.validateOptions = {
				submitHandler: $.proxy(function(form){
					// console.log(form);
					this.options.currentData = this.setCurrentData();
					$(this.element).removeClass('active');
					$(document).trigger('customDataChange', this.options.currentData);
					if(enableWsReorder && this.options.currentData.field_type === 'default_workspace' && Array.isArray(this.options.currentData.workspaces)) {
						this.setWorkspaceOrder();
					}
					this.hideDialog();
				}, this),
				rules: {},
				messages: {},
				onkeyup: false,
				onclick: false,
				ignore: ":hidden, #custom_choices .field_maxlength:not(.required)"
		 	};
	    },
		show: function(element, attachEvents, picklistIds, isRFCAllowedAccount, isRFCFeatureEnabled, supportPortalPath){
			this.element = element;
			// this.options.currentData = $(this.element).data("raw");
			this.instance = $(this.element).data('customfield');
			this.options.currentData = this.instance.getProperties();
			$( this.element ).addClass("active");

			if(jQuery(element).data('df') == true){
				this.options.currentData.default_field_type = true;
			}

			if(this.options.currentData.default_field_type && !$("#nested_a").data("disabled")){
				this.options.currentData.choices = df_categories;
				this.options.currentData.admin_choices = df_categories;
			}

			var formFieldPropsData = {
				obj: this.options.currentData, 
				picklistIds: picklistIds, 
				shared_groups: sharedGroups, 
				shared_ownership_enabled: shared_ownership_enabled, 
				isRFCAllowedAccount: isRFCAllowedAccount,
				isRFCFeatureEnabled: isRFCFeatureEnabled, 
				supportPortalPath: supportPortalPath,
				newField: $(this.element).attr('data-fresh'),
        		global_workspace: (typeof global_workspace !== 'undefined') && global_workspace,
				is_single_ws_mode: window.is_single_ws_mode,
				is_major_incident_enabled: window.is_major_incident_enabled,
				accountMode: window.account_attributes && window.account_attributes.mode
			};
			$(this.options.dialogContainer).html(JST['itil/custom-form/template/formfield_props'](formFieldPropsData));

			this.options.validateOptions = $.extend(true, {}, this.options.validateOptions, $(this.element).data('customfield')['getValidationRules']())
			$(this.options.customPropertiesDiv).validate(this.options.validateOptions);
			
			$.proxy(attachEvents, this.instance)();
			//the width of dialog is changed to accommodate mapped internal groups column for status configuration
			if(this.options.currentData.field_type === 'default_status' && shared_ownership_enabled){
				$(this.options.customPropsModal).css('width', '760px');
			}
			$(this.options.customPropsModal).modal('show');
			(this.options.currentData.field_type === "default_source") && this.handleSourceModalEvents();
			this.initFieldInfoPopover(this.options.currentData.field_type);
		},

		validateDefaultFields: function() {
			// condition added before validation to ensure performance in heavy load accounts
			return (this.options.currentData.default_field_type || jQuery('#default_field_type_check').length)
				? jQuery('#CustomProperties').valid()
				: true;
		},

		initFieldInfoPopover: function(fieldType) {
			var $el = jQuery('[rel=field-info-popover].' + fieldType);
			if ($el.length) {
				$el.popover({
					delayOut: 500,
					offset: 10,
					html: true,
					template: '<div class="dbl_left arrow source_info_arrow"></div><div class="hover_card inner source_info_help"><div class="content"><p></p></div></div>',
					content: function(){
						return $el.data('text');
					}
				});
			}
		},

		handleSourceModalEvents: function() {

			var $modal = $(this.options.customPropsModal);
			var $warningMsg = $("#no-visible-src-warning");
			var $modalSubmitBtn = $modal.find("#PropsSubmitBtn");
			var visibilityToggleSelector = "input[type='checkbox'][name='src-visibility-toggle']";

			var checkVisibleSrcCount = function(el) {
				var totalVisibleSources = $(el).find("fieldset:visible").find(visibilityToggleSelector).filter(":checked").length;
				if(totalVisibleSources > 0) {
					$warningMsg.css("visibility", "hidden");
					$modalSubmitBtn.removeClass("disabled");
				} else {
					$warningMsg.css("visibility", "visible");
					$modalSubmitBtn.addClass("disabled");
					$modal.find(".modal-body").animate({ scrollTop: 0 }, 400);
				}
			};

			// Source - visibility toggle handler
			$modal.off("change").on("change", visibilityToggleSelector, function(e){
				e.preventDefault();
				checkVisibleSrcCount($(this).closest("#custom_choices"));
				return false;
			});

			// Will be triggered on every choice row addition/removal for validation
			$modal.off("validateVisibleSrcCount").on("validateVisibleSrcCount", function(e){
				e.preventDefault();
				checkVisibleSrcCount($(this).find("#custom_choices"));
				return false;
			});

			// Validate once shown
			$("body").on("shown.bs.modal", this.options.customPropsModal, function(){
				checkVisibleSrcCount($modal.find("#custom_choices"));
			});
		},

		setCurrentData: function(){
			$(this.element).data("fresh", false);
			return $(this.element).data('customfield')['setProperties']();
		},

		closeDialog: function(e) {
			if($(this.element).data("fresh")) {
				$(this.element).remove(); 
			}
			$( this.element ).removeClass('active');
			this.detachEvents();
		},

		detachEvents: function() {
			$(document).off('click.dialog-events')
						.off('keyup.dialog-events')
						.off('change.dialog-events');
		},

		hideDialog: function(){ 
			$(this.element).removeClass('active');
			$(this.options.customPropsModal).modal('hide');
		},
			
   		destroy: function() {
			return this.each(function() {
				$(this).removeData('customFieldDialog');
			});
		},

		setWorkspaceOrder: function() {
			const newPosHash = $H();
			const sortedListIds = jQuery(this.options.customPropertiesDiv + ' .workspace-field-reorder li').map(function() {
				return jQuery(this).data('workspaceId');
			}).get();
			// sort the original workspaces list and get the new positions
			this.options.currentData.workspaces.sort((a, b) => sortedListIds.indexOf(a.id) - sortedListIds.indexOf(b.id));
			this.options.currentData.workspaces.forEach((ws, index) => {
				newPosHash.set(ws.id,  index + 1);
			});
			jQuery('#workspace_reorder_values').val(newPosHash.fs_toJSON());
		}
  };
})(window.jQuery);