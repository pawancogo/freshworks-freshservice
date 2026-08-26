//initialize AddPeople Modal with FSModal and PowerSelect
var InitiateAddPeople = function(options) {
	this.data = options.data;
	this.ticketSharers = this.data.ticket.ticket_sharers;
	this.savedSharerIds = this.ticketSharers && this.ticketSharers.map(function (val) { return val.id }) || [];
	this.restoreCcEmails = [];
	this.portalUserSearch = API_URLS.ticket.portalUserSearch;
	this.ctx = CURR_PAGE_CONTEXT.ctx;
	this.apiBaseUrl = API_URLS.ticket.show + '/' + this.ctx.params.ticketId;
	this.canCcAnyEmail = options.canCcAnyEmail;
	this.getEmails = options.getEmails;
	this.attachAddPeopleSelectEvents = options.attachAddPeopleSelectEvents;
	this.initiateTooltip = options.initiateTooltip;
	this.onboardingShow = options.data.ticket.onboarding;
	this.init();
}

InitiateAddPeople.prototype = { 
	init: function () {
		this.addPeopleModal();
		this.renderCcEmails();
		this.renderSharers();
		this.attachAddPeopleSelectEvents();
		this.copySharerToCc();
		this.initiateTooltip();
		this.afterInit();
	},

	addPeopleModal: function () {
		var errorMessages = ['invalid_users', 'current_user_not_part_of_any_department', 'shared_users_not_part_of_current_user_departments'];
		var self = this,
			templateData = {ticketSharers: self.ticketSharers, onboarding: self.onboardingShow},
			add_people_modal = FSModal({
			title: (!this.onboardingShow) ? I18n.t('portal.tickets.share_ticket') : I18n.t('portal.tickets.add_people_title'),
			template: 'add_people',
			template_data: templateData,
			submit_label: I18n.t('portal.ok'),
			modal_width: '50%',
			modal_class: 'add-people-modal',
			submit_callback: function () {
				var selected_options = $('#add-people-dropdown').powerselect('value'),
					payload = {
						'helpdesk_ticket': {
							'cc_email': {
								'cc_emails': selected_options.join()
							}
						}
					}, sharer_ids;
				if (PORTAL.show_sharers && !self.onboardingShow) {
					sharer_ids = $('#share-people-dropdown').powerselect('idValues')
					payload['helpdesk_ticket']['sharer_ids'] = sharer_ids.join();
					if((sharer_ids.length + self.ticketSharers.length) > 50) {
						new FSToastr({
							message: I18n.t('portal.max_sharer_emails_added'),
							type: 'error'
						}, true);
						return;
					}
				}

				performServerCall({
					url: self.apiBaseUrl + '/add_people',
					type: 'PUT',
					data: payload
				}).then(function (response) {
					var errorResponses = response.dropped_emails;
					if (errorResponses && errorResponses.length) {
						var message = '<b>' + I18n.t('portal.tickets.cc_emails_success') + '</b>';
						message += '<b>' + I18n.t('portal.tickets.cc_emails_failure') + ':</b>';
						errorResponses.forEach(function (item) {
							message += '<br/>' + item;
						});
						new FSToastr({
							message: message,
							type: 'error'
						}, true);
					} else {
						var added_emails = response.added_emails,
							removed_emails = response.removed_emails,
							added_sharers = response.added_sharers || [],
							message = '';
						if (PORTAL.show_sharers && !self.onboardingShow) {
							if (added_emails.length) {
								message += '<b>' + I18n.t('portal.added_emails_to_watchers', { added_emails: added_emails.length }) + '</b><br/>';
							}
							if (removed_emails.length) {
								message += '<b>' + I18n.t('portal.removed_emails_from_watchers', { removed_emails: removed_emails.length }) + '</b>';
							}
							if (added_sharers.length) {
								message += '<b>' + I18n.t('portal.added_sharers_to_ticket', { email_count: added_sharers.length }) + '</b>';
							}
						} else {
							if (added_emails.length) {
								message += '<b>' + I18n.t('portal.added_emails_to_cc', { added_emails: added_emails.length }) + '</b><br/>';
							}
							if (removed_emails.length) {
								message += '<b>' + I18n.t('portal.removed_emails_from_cc', { removed_emails: removed_emails.length }) + '</b>';
							}
						}
						if (message != '') {
							new FSToastr({
								message: message,
								type: 'success'
							}, true);
						}
					}
					window.activeEle = '.add-people-content';
					ticketShow(self.ctx);
				}).catch(function (err) {
					var err_msg = JSON.parse(err.responseText).error;
					if (err_msg === 'max_limit_exceeded') {
						new FSToastr({
							message: I18n.t('portal.max_sharer_emails_added'),
							type: 'error'
						}, true);
					} else if (errorMessages.includes(err_msg)) {
						new FSToastr({
							message: I18n.t('portal.' + err_msg),
							type: 'error'
						}, true);
					}
				})

				add_people_modal.hide();
			}
		});
	},

	renderCcEmails: function () {
		var requesterField = this.data.ticket_fields.filter(function (field) {
			return field.field_type == 'default_requester';
		}), canCcAnyEmail, addPeopleData = this.data,
		powerSelectOpts = {
			el: document.getElementById('add-people-dropdown'),
			class: 'search-people',
			valueList: this.getEmails(this.data.ticket.cc_emails),
			multiselect: true,
			addFreeText: true,
			listContainer: document.getElementById('add-people-selected-values'),
			validateFreeText: function (val) {
				// email regex taken from https://stackoverflow.com/a/46181/2076529
				var email_regex = EMAIL_REGEX,
					result = val && email_regex.test(val.toLowerCase());
				return result;
			},
			placeholder: I18n.t('portal.tickets.add_cc_placeholder'),
			optionTemplate: 'cc_email_option'
		};
		requesterField = requesterField.length && requesterField[0];
		canCcAnyEmail = requesterField && requesterField.field_options.portalcc && requesterField.field_options.portalcc_to === 'all';
		if (requesterField.field_options.portalcc) {
			if (requesterField.field_options.portalcc_to == 'company') {
				powerSelectOpts.placeholder = I18n.t('portal.tickets.add_dep_cc_placeholder');
				powerSelectOpts.addFreeText = false;
			}
			powerSelectOpts.ajax = {
				url: API_URLS.ticket.ccSearch,
				data: function (term) {
					return {
						query: term
					}
				},
				method: 'GET'
			};
			powerSelectOpts.templateData = function (params) {
				return CcFieldUtils.getTemplateData(params.cc_emails, '#add-people-dropdown', canCcAnyEmail, addPeopleData);
			};
		}
		new PowerSelect(powerSelectOpts);
	},

	renderSharers: function () {
		var self = this,
			sharerPowerSelectOpts = {
				el: document.getElementById('share-people-dropdown'),
				autocomplete: true,
				ajax: {
					url: this.portalUserSearch,
					data: function (t) { return { query: t } },
					method: 'GET'
				},
				templateData: function (result) {
					var output = [],
						sharerEmails = jQuery('#share-people-dropdown').powerselect('valueList');

					result.results.forEach(function (user) {
						if (self.savedSharerIds.indexOf(user.id) == -1 && user.id !== self.data.ticket.requester_id && sharerEmails.indexOf(user.email) === -1) {
							output.push({
								text: user.email,
								id: user.id
							})
						}
					});
					return output;
				},
				customOnOptionSelect: function(event, selectUi) {
					var targetElement = selectUi.getTargetOption(event.target),
						index = parseInt(targetElement.getAttribute('data-index')),
						remoteValue = selectUi.remoteData[index],
						ccEmails = jQuery('#add-people-dropdown').powerselect('valueList');

					selectUi.onRemoteOptionSelect(event);
					selectUi.handleMultiSelect();
					if (jQuery('#sharer-to-cc').is(':checked')) {
						ccEmails.push(remoteValue.text);
						ccEmails = ccEmails.filter(self.getUniqueVal)
						jQuery('#add-people-dropdown').powerselect('setMultiSelectSearchValue', '', ccEmails);
					}
				},
				class: 'search-people',
				inputName: 'sharer-for',
				inputId: 'sharer-input',
				inputClass: 'required email',
				value: '',
				getOptIDs: true,
				multiselect: true
			};
		if (PORTAL.show_sharers && !this.onboardingShow) {
			new PowerSelect(sharerPowerSelectOpts);
			var emailNotificationInfo = {
				targetParent: document.getElementById('send-email-notification'),
				targetSelector: '.send-email-notification-msg',
				tooltipText: I18n.t('portal.tickets.send_email_notification')
			},
			sharePeopleInfo = {
				targetParent: document.getElementById('share-people'),
				targetSelector: '.share-people-info',
				tooltipText: I18n.t('portal.tickets.share_people_info')
			};

			FsTooltip(emailNotificationInfo);
			FsTooltip(sharePeopleInfo);
		}
		if (!this.onboardingShow) {
			var ticketWatcherInfo = {
				targetParent: document.getElementById('ticket-watcher'),
				targetSelector: '.ticket-watcher-info',
				tooltipText: I18n.t('portal.tickets.ticket_watcher_info'),
				offsetLeft: 15
			};
			FsTooltip(ticketWatcherInfo);
		}
	},

	getUniqueVal: function(value, index, self) { 
		return self.indexOf(value) === index;
	},

	copySharerToCc: function () {
		var self = this;
		$('#sharer-to-cc').off('click').on('click', function () {
			var sharerEmails = jQuery('#share-people-dropdown').powerselect('valueList'),
				ccEmails = jQuery('#add-people-dropdown').powerselect('valueList');
			if (!self.restoreCcEmails.length) {
				self.restoreCcEmails = self.restoreCcEmails.concat(ccEmails);
			}
			if (jQuery(this).is(':checked')) {
				ccEmails = ccEmails.concat(sharerEmails);
				ccEmails = ccEmails.filter(self.getUniqueVal)
			} else {
				ccEmails = self.restoreCcEmails;
			}
			jQuery('#add-people-dropdown').powerselect('setMultiSelectSearchValue', '', ccEmails);
		})
	},

	afterInit: function () {
		$('#fs-modal .modal-buttons .submit-button').attr('disabled', $('#add-people-dropdown').powerselect('value').length == 0);
		$('#share-people-dropdown .search-select').on('change', this.enableSubmit);
		$('#add-people-dropdown').on('update', this.enableSubmit);
	},

	enableSubmit: function() {
		$('#fs-modal .modal-buttons .submit-button').attr('disabled', false).attr('aria-disabled', false);
	}

}
