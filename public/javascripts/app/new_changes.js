window.App = window.App || {};
window.App.Changes = window.App.Changes || {};

(function ($) {
	"use strict";

	App.Changes.Create = {

		onFirstVisit: function (data) {
			this.onVisit(data);
		},
		onVisit: function (data) {
			CreateChange.init();
		},
		onLeave: function (data) {
			CreateChange.unBindEvents();
		}
	};
}(window.jQuery));

var CreateChange = {

	init: function(){
		this.cacheDOM();
		this.bindEvents();
		invokeRedactor('itil_change_change_body_attributes_description_html', 'ticket');
		ChangeTemplate.init();
		ChangeForm.init();
	},

	cacheDOM: function(){
		this.$el = jQuery("#change-fields-wrapper");
		this.$createForm = this.$el.find('#NewChange');
		this.$body = jQuery('body');
	},

	unBindEvents: function(){
		this.$el.off('.NewChange');
		this.$createForm.off('.newChange');
		this.$body.off('.newChange');
		ChangeForm.unBindEvents();
		ChangeTemplate.destroy();
	},

	bindEvents: function(){
		this.$createForm.on('submit.newChange', function(){
			var _form = jQuery("#NewChange");
			if(_form.valid()){
				if (_form.find('input[name="cc_emails[]"]').length >= 50) {
					alert('You can add upto 50 CC emails');
					return false;
				}
				jQuery("#itil_change_submit").text(jQuery("#itil_change_submit").data('loading-text')).attr('disabled', true);
				jQuery("#itil_change_submit").next().attr('disabled', true);
				jQuery(".cancel-btn").attr('disabled', true);
			}
		});

			 this.$el.on("click.newChange", "#add_requester_btn_proxy", function(ev){
	              ev.preventDefault();
	              jQuery('#add_requester_btn').trigger("click");
        	  });
	}
}

var ChangeForm = {
	init: function(){
		this.cacheDOM();
		this.$requester.focus();
		this.bindEvents();
	},

	cacheDOM: function(){
		this.$el = jQuery("#change-fields-wrapper");
		this.$requester = this.$el.find('input.requester');
		this.$groupselector = this.$el.find('#itil_change_group_id');
		this.$agentselector = this.$el.find('#itil_change_responder_id');
	},

	bindEvents: function(){
		this.groupToAgent();
		this.validateAttachment();
	},

	unBindEvents: function(){
		this.$el.off('.changeForms');
		this.$groupselector.off('.changeForms');
	},
    
    // this is not used in change new page. load_agent_for_group is used to populate agents based on group in new change.
	groupToAgent: function(){
		var _this = this;
		this.$groupselector.on("change.changeForms", function(e){
			var prev_val = _this.$agentselector.val();
			_this.$agentselector.html("<option value=''>...</option>");
			var url = prev_val == "" ? '/helpdesk/commons/group_agents/'+this.value : '/helpdesk/commons/group_agents/'+this.value+"?agent="+prev_val;
			jQuery.get(url).done(function(data){
				_this.$agentselector.html(data).trigger('change');
			});
		}).trigger("change");
	},

	validateAttachment: function(){
		jQuery('.invalid_attachment a').livequery(function(){
			jQuery(this).text(jQuery(this).text().substring(0,19)+"...");
		});
	}
}

var SubmitCollisionDetector = function (url, submitFn, isEnabled){

		this.url = url;
		this.submitFn = submitFn;
		this.initialData = {};
		this.isEnabled = true;
		this.isEditForm = false;
		this.id = -1;

		this.attachHandler = function() {
				jQuery(document).off('click.collision').on("click.collision", '#collision_error-submit', function (e) {
						submitFn();
						jQuery('#collision_error').modal('hide');
				});
		};

		this.collisionHandler = function(resp){
				if (resp.collision){
						// Display the warning banner
						jQuery('#collision-warning').fsBanner({
								content: I18n.t('js_translations.change_windows.asset_collision_warning'),
								canClose: false,
								type: 'warning',
								multiple: false
						});
						var divText = '';
						var result = resp.result;
						for (var asset in result) {
								var changeArray = result[asset];
								var collisionText = asset + " - ";
								changeArray.forEach(function(changeObj, index) {
												for(var changeId in changeObj){
																collisionText += "<a href='"+changeObj[changeId]+"#ci' target='_blank'>"+changeId+"</a>" +" ";
												}
										}
								)
								divText += collisionText+"<br /><br />";
						}
						jQuery("#asset_warning").html(divText);

						jQuery('#collision-confirm').trigger('click');
				} else{
						submitFn();
				}
		};

		// to be called in jquery ready - initial data - useful during edit/update
		this.setInitialData = function(isEditForm, id, hasAssets){
				this.initialData = {
						startDate :  jQuery("#itil_change_planned_start_date_date").val(),
						startTime :  jQuery("#itil_change_planned_start_date_time").val(),
						endDate :  jQuery("#itil_change_planned_end_date_date").val(),
						endTime :  jQuery("#itil_change_planned_end_date_time").val(),
						assetIds : jQuery("#itil_change_cmdb_requests_attributes_item_ids").val()
				};
				if (isEditForm){
						this.isEditForm = true;
						this.id = id;
						this.hasAssets = hasAssets;
				}
				this.attachHandler();
		};

		// current data for compare and decide if we need ajax call, and for constructing payload
		this.currentData = function() {
				return {
						startDate :  jQuery("#itil_change_planned_start_date_date").val(),
						startTime :  jQuery("#itil_change_planned_start_date_time").val(),
						endDate :  jQuery("#itil_change_planned_end_date_date").val(),
						endTime :  jQuery("#itil_change_planned_end_date_time").val(),
						assetIds : jQuery("#itil_change_cmdb_requests_attributes_item_ids").val()
				};
		};

		this.compareDateTime = function(currData){
				return (this.initialData.startDate != currData.startDate) ||
						(this.initialData.startTime != currData.startTime) ||
						(this.initialData.endDate != currData.endDate) ||
						(this.initialData.endTime != currData.endTime);
		};
		this.isAssetUpdated = function(currData){
				return (this.initialData.assetIds != currData.assetIds);
		};
		this.isClosedChange = function(){
				return (jQuery('#itil_change_status').val() == 6);
		};

		// Decides if we need to fire backend call to check collision - returns true only if start date/end date is changed and assets present.
		this.needsBackendCall = function(){
				if (this.isClosedChange()){
						return false;
				}
				var currData = this.currentData();

				// For edit forms - when date time changed, or when asset has been updated
				if(this.isEditForm){
						if(this.compareDateTime(currData) && (this.hasAssets || this.isAssetUpdated(currData) || currData.assetIds)){
								return true;
						}
						return false;
				}
				// For new forms - when asset exists
				else {
						return currData.assetIds;
				}
		};

		this.buildPayload = function(){
				var currData = this.currentData();
				return {
						"id" : this.id,
						"start_date": currData.startDate,
						"start_time": currData.startTime,
						"end_date": currData.endDate,
						"end_time": currData.endTime,
						"item_ids": currData.assetIds
				};
		};

		this.makeAjaxCall = function(){
				privateApiAjax({
						type: "GET",
						url: this.url,
						data: this.buildPayload(),
						contentType: "application/json",
						success: this.collisionHandler
				});
		};

		this.execute = function(){
				// if collision detection is needed make an ajax call.
				if(this.isEnabled && this.needsBackendCall()){
						this.makeAjaxCall();
				} else{
						// just allow the flow to continue
						this.submitFn();
				}
		};
}