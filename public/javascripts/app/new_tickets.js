
window.App = window.App || {};
window.App.Tickets = window.App.Tickets || {};

(function ($) {
	"use strict";

	App.Tickets.Create = {

		onFirstVisit: function (data) {
			this.onVisit(data);
		},
		onVisit: function (data) {
			CreateTicket.init();
		},
		onLeave: function (data) {
			CreateTicket.unBindEvents();
		}
	};
}(window.jQuery));


var CreateTicket = {

	init: function(){
		this.cacheDOM();
		this.bindEvents();
		invokeRedactor('helpdesk_ticket_ticket_body_attributes_description_html', 'ticket');
		TicketTemplate.init();
		TicketForm.init();
	},

	cacheDOM: function(){
		this.$el = jQuery("#ticket-fields-wrapper");
		this.$createForm = this.$el.find('#NewTicket');
		this.$body = jQuery('body');
	},

	unBindEvents: function(){
		this.$el && this.$el.off('.newTicket');
		this.$createForm && this.$createForm.off('.newTicket');
		this.$body && this.$body.off('.newTicket');
		TicketForm.unBindEvents();
		TicketTemplate.destroy();
	},

	bindEvents: function(){
		this.$body.on('click.newTicket', '#helpdesk_ticket_submit', function(){
			var form = jQuery("#NewTicket");
			if(form.valid()) {
				form.find("input[type='file'][id*='_file']").prop("disabled", true);
				form.submit();
			}
		});

		this.$createForm.on('submit.newTicket', function(){
			var _form = jQuery("#NewTicket");
			if(_form.valid()){
				// preventing the ticket properties from update for setOptions
				if(_form.data('isSetOptionsUsed')) {
					var dropDownSelect = jQuery('#NewTicket ul li select');
					for(var i = 0; i < dropDownSelect.length; i++) {
						if(jQuery(dropDownSelect[i]).data('valueCleared')) {
							return false;
						}
					}
					_form.data('isSetOptionsUsed', false);
				}

				if (_form.find('input[name="cc_emails[]"]').length >= MAX_EMAIL_COUNT) {
					alert('You can add upto ' + MAX_EMAIL_COUNT + 'CC emails');
					return false;
				}
				jQuery("#helpdesk_ticket_submit").text(jQuery("#helpdesk_ticket_submit").data('loading-text')).attr('disabled', true);
				jQuery("#helpdesk_ticket_submit").next().attr('disabled', true);
				jQuery(".cancel-btn").attr('disabled', true);
			}
		});

		this.$body.on('click.newTicket', 'a[name="action_save"]', function(ev){
				preventDefault(ev);
				var _form = jQuery("#NewTicket");
				_form.find("input[type='file'][id*='_file']").prop("disabled", true);
				if(jQuery(this).prop('id') == 'save_and_close') {
					jQuery('#helpdesk_ticket_status').val(TICKET_STATUS.CLOSED);
					jQuery('#helpdesk_ticket_status').trigger('change');
				}
				else {
					_form.append(new FS_Element('input', {
						type: 'hidden',
						name: 'save_and_create',
						value: true
					}));
				}
				_form.submit();
			});

			this.$body.on('click.newTicket', 'a[rel="ticket_canned_response"]', function(ev){
				ev.preventDefault();
    		  	jQuery("#canned_response_show").attr('data-tiny-mce-id', "#helpdesk_ticket_ticket_body_attributes_description_html");
				jQuery('#canned_response_show').trigger('click');
			});

			 this.$el.on("click.newTicket", "#add_requester_btn_proxy", function(ev){
	              ev.preventDefault();
	              jQuery('#add_requester_btn').trigger("click");
			  });
			
			  jQuery('body').on('change.newTicket', '#NewTicket', function(ev){
				if(jQuery(ev.target).data('valueCleared')) {
					jQuery(ev.target).data('valueCleared', false);
				}
			})
	}
}

var TicketForm = {
	init: function(){
		this.cacheDOM();
		this.$requester.focus();
		this.bindEvents();
	},

	cacheDOM: function(){
		this.$el = jQuery("#ticket-fields-wrapper");
		this.$requester = this.$el.find('input.requester');
		this.$groupselector = this.$el.find('#helpdesk_ticket_group_id');
		this.$agentselector = this.$el.find('#helpdesk_ticket_responder_id');
		this.$tagsholder = this.$el.find("#helpdesk_tags");
		this.$workspaceselector = this.$el.find('#helpdesk_ticket_workspace_id');
	},

	bindEvents: function(){
		this.groupToAgent();
		this.validateAttachment();
	},

	unBindEvents: function(){
		this.$el && this.$el.off('.ticketForms');
		this.$groupselector && this.$groupselector.off('.ticketForms');
		this.$tagsholder && this.$tagsholder.select2('destroy');
	},

	groupToAgent: function(){
		var _this = this;

		this.$groupselector.on("change.ticketForms", function(e){

			var prev_val = _this.$agentselector.val();
			_this.$agentselector.html("<option value=''>...</option>");

			var url = prev_val == "" ? '/helpdesk/commons/group_agents/'+this.value : '/helpdesk/commons/group_agents/'+this.value+"?agent="+prev_val;

		    jQuery.ajax({
		        type:        'GET',
		        url:         url,
		        data:        { workspace_id: _this.$workspaceselector.val() },
		        contentType: 'application/text',
		        success:     function(data){
		                        _this.$agentselector.html(data).trigger('change');
		                     }
		    });

		}).trigger("change");
	},

	validateAttachment: function(){
		jQuery('.invalid_attachment a').livequery(function(){
			jQuery(this).text(jQuery(this).text().substring(0,19)+"...");
		});
	}
}
