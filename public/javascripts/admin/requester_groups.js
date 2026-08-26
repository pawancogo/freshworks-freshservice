!(function($){
	window.reqGroupsFromActions = ProtoClass.create({
		initialize: function(opts){
			this.doms = {
				descriptionLink: jQuery(".description-link"),
				submitBtn: jQuery('#itil_requester_group_submit'),
				reqListField: jQuery('#itil_requester_group_requesters_list'),
				memTable: jQuery('.member-table'),
				pagelessDiv: jQuery('#pageless-container'),
				noMemSection: jQuery('.no-member-section'),
				saveMembers: jQuery(".save-members")
			};
			this.requesterList = [];
			this.updatedRequestersList = [];
			this.addEmailDomainValidator();
		},
		newPageActions: function(options){
			var self = this;
			var opts = options;
			var searchBoxRequestersList = [];

			var select2_requester_results = function(result, container, query) {
				var display_result = "";
				if(opts.isMSPEnabled && result.workspaces && result.workspaces.length) {
					display_result += result.workspaces[0].name + " / ";
				}
				display_result += "<b>"+ result.name + "</b>";
				display_result += " &lt;" + result.email + "&gt;" ;
				return display_result;
			};
			var select2_requester_format = function(result, container, query) {
				return result.name;
			};

			jQuery(".condition-type-desc").click(function(e){
				e.preventDefault();
				jQuery(".form-links, .manual-group-form, .members-add-heading").remove();
				jQuery(".conditional-group-form, .member-table, .members-heading, .conditional-add-heading").removeClass('hide');
				self.doms.submitBtn.removeClass('disabled');
			});

			jQuery(".manual-type-desc").click(function(e){
				e.preventDefault();
				jQuery(".conditional-group-form, .form-links, .members-add-heading").remove();
				jQuery(".manual-group-form, .member-table, .members-heading, .manual-add-heading").removeClass('hide');
				self.doms.submitBtn.removeClass('disabled');
			});

			self.doms.descriptionLink.click(function(e){
				e.preventDefault();
				jQuery(this).hide();
				jQuery(".description-field").show();
			});

			jQuery('#requester-groups-warning').fsBanner({
				content: I18n.t('js_translations.requesters_groups.warning_text'),
				canClose: false,
				type: 'warning',
				multiple: false
			});

			self.doms.reqListField.select2({
				placeholder: opts.addReqPlaceholder,
				multiple: true,
				minimumInputLength: 2,
				allowClear: true,
				data: [],
				ajax: {
					url: opts.reqSearchPath,
					dataType: 'json',
					data: function (term) {
						var params = {
							q: term,
							req_group_id: opts.req_group_id
						};
						if(opts.isMSPEnabled) {
							if(opts.currentWorkspaceId === 1) {
								params['include_workspaces'] = true;
							}
							else {
								params['workspace_id'] = opts.currentWorkspaceId;
							}
						}
						return params;
					},
					results: function (data) {
						var results = [];
						jQuery.each(data.results, function(i, item){
							results.push({id: item.id, name: item.value, email:item.email, workspaces: item.workspaces});
						});
						results = _.uniq(results, true, function(val){ return val.id });
						return {results: results}
					}
				},
				specialFormatting: true,
				formatResult: select2_requester_results,
				formatSelection: select2_requester_format,
				formatNoMatches: function () { return I18n.t('js_translations.requesters_groups.no_matching_users_found'); },
				formatInputTooShort: function (input, min) {
					return I18n.t("js_translations.enter_characters", {char_count: (min - input.length)}); 
				}
			});

			self.manualSelect2Events();
		},
		editPageActions: function(options){
			var self = this;
			var opts = options;
			var requesterHbsTemplate = HBSUtils.getTemplate('requester_row');

			self.requesterList = opts.requesterList;

			self.doms.noMemSection.hide();

			new HBSComponent({
				el: self.doms.memTable,
				compiledTemplateFn: requesterHbsTemplate,
				append: true,
				data: {req_list: self.requesterList, isManualForm: opts.isManualForm, blankLogoPath: opts.blankLogoPath, canShowClient: opts.canShowClient}
			});
			
			self.checkMemberCount();

			jQuery(".members-heading").removeClass('hide');

			if(!opts.isManualForm) {
				jQuery(".delete-button").remove();
				jQuery(".conditional-add-heading").show();
			} else {
				jQuery(".manual-add-heading").show();
			}

			self.doms.memTable.show();

			jQuery('body').on('click', '.delete-button', function(){
				var $reqRow = jQuery(this).parent('.member-row');
				var reqId = $reqRow.data('id');
				$reqRow.slideUp();
				self.requesterList = _.reject(self.requesterList, function(obj){ return obj.id == reqId; });
				self.updatedRequestersList.push(reqId);
				self.checkMemberCount();
			});

			jQuery('#itil_requester_group_submit').on('click', function(){
				self.doms.reqListField.val(self.updatedRequestersList);
			});


			self.doms.pagelessDiv.pageless({
				url: opts.groupUrl,
				currentPage: 1,
				totalPages: opts.totalPages,
				complete: function(e){
					var nextList = JSON.parse(e);
					var newRequesterList = [];
					var $loader = self.doms.pagelessDiv.find('#pageless-loader');
					self.doms.pagelessDiv.text('').show().append($loader);
					jQuery.each(nextList.group_requesters, function(k,v){
						newRequesterList.push(v);
						self.requesterList.push(v);
					});
					new HBSComponent({
						el: self.doms.memTable,
						compiledTemplateFn: requesterHbsTemplate,
						append: true,
						data: {req_list: newRequesterList, isManualForm: opts.isManualForm, blankLogoPath: opts.blankLogoPath, canShowClient: opts.canShowClient}
					});
				}
			});

		},

		checkMemberCount: function() {
			if(this.requesterList.length === 0){
				this.doms.noMemSection.show();
				this.doms.saveMembers.addClass('hide');
			}
		},

		manualSelect2Events: function() {
			var self = this;

			self.doms.reqListField.on('select2-selecting', function(e){
				self.requesterList.push(e.choice);
				self.updatedRequestersList.push(e.choice.id);
				self.doms.saveMembers.removeClass('hide');
			});

			self.doms.reqListField.on('select2-removing', function(e){
				self.requesterList = _.reject(self.requesterList, function(obj){ return obj.id == e.choice.id; });
				self.updatedRequestersList = _.reject(self.updatedRequestersList, function(obj){ return obj == e.choice.id; });
				self.checkMemberCount();
			});

		},
		addEmailDomainValidator: function() {
			jQuery.validator.addMethod('email_domains_field', function(value, element) {
				var $reqRuleCondition = jQuery('#requester_rule_condition');
				var $parentElement = jQuery(element).parents('.filter');
				$parentElement.siblings('div.email-domain-error').remove();
				var email_domain = value.trim();
				if(email_domain === "" || ItilUtil.REGEX_EMAIL_DOMAIN.test(email_domain)) {
					$parentElement.removeClass('error-border');
					return true;
				} else {
					$reqRuleCondition.conditionFilter('validate');
					$parentElement.addClass('error-border');
					jQuery("<div class='email-domain-error'>"+I18n.t('js_translations.invalid_email_domain')+"</div>").insertAfter($parentElement);
					return false;
				}
			}, '');
		}
	});
})(window.jQuery);