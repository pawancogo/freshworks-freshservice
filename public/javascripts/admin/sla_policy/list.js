(function($) {
	var moduleMap = {
		change: {
			listId: "#change_sla_policy",
			apiPath: "/change_sla_policies",
			resKey: "sla_policies"
		},
		problem: {
			listId: "#problem_sla_policy",
			apiPath: "/problem_sla_policies",
			resKey: "sla_policies"
		}
	}
	
	
	
	window.SLAPolicyList = {
		metaData: {},
		selectedModule: "",
		policyList: {},
		errorHandler(resp) {
			if (resp.status === 404) {
			    ItilUtil.handleCommonAjaxErrorsHbs(resp.status);
			}
			var respText = jQuery.parseJSON(resp.responseText);
			var toastMsg;
			if (respText.errors) {
			    toastMsg = respText.errors[0].message;
			} else if(respText.message) {
			    toastMsg = respText.message;
			}
			else {
				toastMsg = I18n.t('js_translations.common.something_went_wrong')
			}
			ItilUtil.showToastr(toastMsg, "error");
		},
		
		generateTogglebutton(id) {
			var self = this;
			$(id + ' .activate').itoggle({
				checkedLabel: 'On',
				uncheckedLabel: 'Off'
			}).change(function() {
				var activate = $(this);
				var policyId = activate.parents('tr').data("row-id");
				var toggleButton = activate.siblings().first();
				privateApiAjax({
					url: API_V2_PATH + ESM_UTILS.url_generator(
						self.metaData.current_workspace_id,
						moduleMap[self.selectedModule].apiPath
					) + "/" + policyId ,
					type: 'PUT',
					dataType: 'json',
					contentType: 'application/json',
					data: ItilUtil.protoJSONStringify({ 'active' : toggleButton.hasClass('active')}),
					success: $.proxy(function(){
						self.policyList[self.selectedModule] = null;
						self.loadListItems()
					}, this),
					error: self.errorHandler
				});		
			});
		},
		
		attachListPageEvents(reorder) {
			var self = this;
			
			if(reorder) {
				$(".sla-policy-reorder .reorder-cancel").on("click", function() {
					self.paintListPage(self.policyList[self.selectedModule]);
				})
				
				$(".sla-policy-reorder .reorder-save").on("click", function() {
					var reorderlist = {};
					$.each($(".sortable-list li"), function(index, item){
						itemId = $(item).data('item-id');
						reorderlist[itemId] = index + 1;
					})
					privateApiAjax({
						url: API_V2_PATH + ESM_UTILS.url_generator(
							self.metaData.current_workspace_id,
							moduleMap[self.selectedModule].apiPath
						) 
						+ '/reorder',
						type: 'PUT',
						data: ItilUtil.protoJSONStringify({reorderlist}),
						success: $.proxy(function(){
						  self.policyList[self.selectedModule] = null;
						  self.loadListItems();
						}, this),
						error: function() {
						  toastr.error(I18n.t('js_translations.common.something_went_wrong'))
						}
					      }); 
				})
			}
			
			else {
				$("#policy-reorder-btn").on("click", function() {
				self.paintListPage(self.policyList[self.selectedModule], true);
					jQuery('.sortable-list').sortable({
						containment: "parent", 
						tolerance: "pointer",
						items: "li"
					})
				})
				
				$(".sla-policy-list-wrp .item-actions  .dlt-btn").on("click", function(e) {
					var id = $(e.target).parents("tr").data("row-id");
					ItilUtil.showFDPrompt($('#show-sla-delete-warning-' + self.selectedModule));
					$('#confirmDeleteSla' + self.selectedModule +  ' [data-submit="modal"]').off('click.slaDeleteModal').on('click.slaDeleteModal', function() {
						privateApiAjax(
							{
							url: API_V2_PATH +
							     ESM_UTILS.url_generator(
								self.metaData.current_workspace_id,
								moduleMap[self.selectedModule].apiPath + "/" + id
							),
							type: "delete",
							success: $.proxy(function () {
								toastr.success(I18n.t('js_translations.sla_policy.sla_deleted'))
								self.policyList[self.selectedModule] = null;
								self.loadListItems();
							}, this),
							error: self.errorHandler,
						});
					})
				})
				
				if (
					self.metaData.is_multi_workspace_mode
				    ) {
					ESM_UTILS.toggleList(
					    ".sla-policies-table tr.toggle-workspace-list",
					    ".sla-policies-table"
					);
				}

				if (!this.metaData.sla_feature_enabled) {
					$("#enable_sla_feature_toggle").off('change.EnableFeature').on('change.EnableFeature', function () {
						if ($(this).is(':checked')) {
							ItilUtil.createConfirmModal({
								title: I18n.t("js_translations.sla_policy.enable_module_policy_modal." + self.selectedModule + ".title"),
								contentSource: '#sla-feature-enable-modal',
								submit_label: I18n.t('js_translations.proceed'),
								backdrop: 'static',
								cancelCallback: function () {
									jQuery('#enable_sla_feature_toggle').siblings('.toggle-button').toggleClass('active', false);
								}
							})
						}
					});
				}
			}
		},
		getPolicyByWs(policies) {
			var policiesByWs = {};
			policies.forEach(function(policy) {
				(policiesByWs[policy.workspace_id] = policiesByWs[policy.workspace_id] || []).push(policy);
			})
			
			return policiesByWs;
		},
		paintListPage(policies, reorder) {
			var showMultiWs = this.metaData.is_multi_workspace_mode && !this.metaData.is_global_workspace;
			var formattedPolicies = policies;
			if(showMultiWs) {
				formattedPolicies = this.getPolicyByWs(policies);
			}
			
			
			var policyByWs = showMultiWs ? formattedPolicies[this.metaData.current_workspace_id] : formattedPolicies;
			var activePolicies = policyByWs && policyByWs.filter(function(policy) {
				return policy.active && !policy.is_default
			})
						
			var template = HBSUtils.getTemplate('sla_policy/index')({
				policies: formattedPolicies,
				reorder,
				metaData: this.metaData,
				showMultiWs,
				showReorderBtn: !reorder && !showMultiWs ? activePolicies.length > 1 : false,
				activePolicies,
				formURLPrefix: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin' +  moduleMap[this.selectedModule].apiPath),
				globalFormURLPrefix: ESM_UTILS.url_generator(1, '/admin' +  moduleMap[this.selectedModule].apiPath),
				enableFeatureUrl: '/admin' +  moduleMap[this.selectedModule].apiPath + '/enable_feature',
				selectedModule: this.selectedModule
			})
			$(moduleMap[this.selectedModule].listId).html(template);
			this.generateTogglebutton('#' + this.selectedModule + '_sla_policy');
			this.attachListPageEvents(reorder);			
		},
		
		orderPolicies(policies) {
			if(policies && Array.isArray(policies)) {
				var activeSla = [], defaultActiveSla = [], nonActiveSla =[];
				
				policies.forEach(function(policy) {
					if(policy.active) {
						if(policy.is_default){ 
							defaultActiveSla.push(policy)
						} else {
							activeSla.push(policy)
						}
					} 
					else {
						nonActiveSla.push(policy)
					}
				})
				
				return activeSla.concat(defaultActiveSla, nonActiveSla);
			}
			return [];
		},
		
		loadListItems() {
			if(!this.policyList[this.selectedModule]) {
				var loader = HBSUtils.getTemplate("loading");
				$(moduleMap[this.selectedModule].listId).html(loader);
				
				privateApiAjax(
					{
					url:
					API_V2_PATH +
					ESM_UTILS.url_generator(
						this.metaData.current_workspace_id,
						moduleMap[this.selectedModule].apiPath
					),
					type: "get",
					success: $.proxy(function (response) {
					this.policyList[this.selectedModule] = this.orderPolicies(response[moduleMap[this.selectedModule].resKey]);
					this.paintListPage(this.policyList[this.selectedModule]);
					}, this),
					error: this.errorHandler,
				});
			}
			else {
				this.paintListPage(this.policyList[this.selectedModule]);
			}
		},
		
		init(module, metaData) {
			this.metaData = metaData;
			this.selectedModule = module;
			this.loadListItems();
		}
	}
})(jQuery);