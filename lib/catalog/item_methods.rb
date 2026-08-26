module Catalog::ItemMethods
  extend ActiveSupport::Concern

	include Catalog::FormservMethods
	include ::Bot::ItemMethods
	include FormatDates
	include BusinessRules::ModelHelper
	include Itam::AssetAvailabilityParamsHelper

  included do
    before_action :load_category, only: [:index, :fetch_catalog_items, :fetch_paginated_items, :search_catalog_items]
    before_action :check_ticket_permission, only: :purchase_order, if: :is_portal?
    before_action :load_item, only: [:show, :purchase_order, :additional_items]
    before_action :load_service_request, only: [:fetch_requested_item, :update_requested_item,
                  :detach_requested_item, :add_additional_items]
    before_action :load_requested_item, only: [:fetch_requested_item, :update_requested_item]
    before_action :load_items, only: [:fetch_catalog_items, :fetch_paginated_items, :search_catalog_items, :paginate_searched_items]
    before_action :load_locations, only: [:show, :fetch_requested_item]
    before_action :load_loaner_item, only: [:find_availability]
    before_action :check_item_permission, only: :purchase_order, unless: :is_native_mobile?
    before_action :validate_mandatory_attachment, :validate_params, only: [:purchase_order]
  end

  def purchase_order
		respond_to do |format|
			if order_placed
				if (@service_request.accessible_in_helpdesk?(current_user)) || (@service_request.requester_id == current_user.id)
					format.html { redirect_to redirection_url(@service_request) }
					format.json {render :json => @service_request.as_json({:root => "service_request",
						:tailored_json => true,:except => [:account_id,:import_id,:cc_email],
						:include => {:requested_catalog_items=> {:except => [:account_id],:methods => [:custom_field_values]}}},
						deep:false)
							}
				else
					if current_user.helpdesk_agent?
						format.html { redirect_to( "/helpdesk/tickets", :notice => "#{I18n.t('flash.general.access_denied')}")}
					else
						format.html { redirect_to( "/support/catalog/items", :notice => t("catalog.service_request.denied_success_message",ticket_id: "#{@service_request.human_display_id}")) }
					end
					format.json {render :json => {:status => false, :errors => t("catalog.service_request.success_message",ticket_id: "#{@service_request.human_display_id}")}}
				end
				format.nmobile {render :json => {:status => true, :service_request_id => @service_request.display_id}}
			else
				err_message = @service_request.errors.full_messages.join(',')
				flash[:error] = err_message
				format.html { redirect_back(fallback_location: root_path) }
				format.json { render json: { status: false, errors: err_message, req_item_errors: true }, status: 422 }
				format.nmobile {render :json => {:status => false, :errors => err_message}}
			end
		end
	end

  #for editing a requested item in ticket show page
	def fetch_requested_item
		# initiate business rule instance variables for views
		init_service_request_business_rules(
			:edit_form,
			:agent,
			item_id: @requested_item.item.id, req_item_id: @requested_item.id
		) if business_rules_modules_included?

		load_fields(false, false, true)
		render :partial => "/catalog/shared/requested_item_edit_form", :locals => {
								:can_edit_requested_item => can_edit_requested_item?}
	end

	def update_requested_item
		br_params = params.deep_dup
		is_item_editable = add_or_edit_requested_item_via_business_rule?(:update)
		# initiate business rule instance variables for views
		init_service_request_business_rules(
			:edit_form,
			:agent,
			item_id: @requested_item.item.id, req_item_id: @requested_item.id
		) if business_rules_modules_included?

		validate_lookup_field_params(@requested_item.item, params["catalog_requested_item"])
		if is_item_editable
			if @requested_item.loaned?
				params[:catalog_requested_item] = valid_fields_hash(params[:catalog_requested_item])
				params[:catalog_requested_item][:from_date] = Time.zone.parse(params[:catalog_requested_item][:from_date])
				params[:catalog_requested_item][:to_date] = Time.zone.parse(params[:catalog_requested_item][:to_date])
			end

			if business_rules_modules_included?
				br_options = {render: false, context: :catalog_item}
				validate_business_rules(:agent, :edit_form, br_params, nil, @service_request, false, nil, br_options)
			end

			if @service_request.errors.empty? && @requested_item.update(params[:catalog_requested_item])
				locals = { :requested_item => @requested_item}
				init_business_rules_hidden_fields(@service_request.reload, :agent) if business_rules_modules_included?
			else
				load_fields(true, false, true)
				locals = { can_edit: is_item_editable, requested_item: @requested_item, load_edit_form: true, update_error: true}
				locals.merge!(invalid_id_error_message: @service_request.errors[:invalid_id].first) if @service_request.errors.include?(:invalid_id)
				locals.merge!(br_error_msg: @br_err_msg) if @service_request.errors.include?(:business_rules)
			end
		else
			load_fields(true, false, true)
			locals = { can_edit: is_item_editable, requested_item: @requested_item, load_edit_form: true}
			locals.merge!(update_error: true, br_error_msg: I18n.t('js_translations.business_rules.error_messages.edit_service_item_disabled')) if @service_request.errors[:business_rules].any?
		end
		render :partial => "/catalog/request_items/item_info", :locals => locals
	end

	def detach_requested_item
		if @service_request.approval_requested_or_approved?
			render :json => {:status => false}
		else
			@requested_item = @service_request.requested_catalog_items.find(params[:id])
			render :json => {:status => @requested_item.destroy ? true : false}
		end
	end

	def fetch_catalog_items
		respond_to do |format|
			format.nmobile {
				items_array = []
				@items.each { |item|
					items_array << item.to_mob_json({:user => current_user})
				}
				render :json => { :items => items_array }
			}
			format.html {
				render :partial => "/catalog/shared/category_items", :locals => {
					:container => is_portal? ? nil : "#paginate-items-sr", :source => "main"}
			}
		end
	end

	def fetch_paginated_items
		render :partial => "item", :collection => @items
	end

	def search_catalog_items
		respond_to do |format|
			format.nmobile {
				items_array = []
				@items.each { |item|
					items_array << item.to_mob_json({:user => current_user})
				}
				render :json => items_array
			}
			format.html {
				render :partial => "/catalog/shared/category_items", :locals => {
					:container => (is_portal? ? nil : "#paginate-items-sr"), :source => "es"}
			}
		end
	end

	def paginate_searched_items
		render :partial => "item", :collection => @items
	end

	def find_availability
		params[:check_slot] = valid_fields_hash(params[:check_slot])
		from = Time.zone.parse params[:check_slot][:from_date]
 		to = Time.zone.parse params[:check_slot][:to_date]

		selected_assets = fetch_loaner_assets
		return render(json: { availability: false }) if selected_assets.blank?

		condition = "requestable_type = 'Catalog::RequestedItem' and item_id in (?) and from_date < ? && to_date > ?"

		reserved_assets = reserved_assets_for(selected_assets, from, to, condition)
 		avail_assets = (selected_assets - reserved_assets)
 		if avail_assets.present?
 			render :json => {:availability => true,:values => nil,:temp_id => avail_assets.first } and return
 		end

 		interval = to - from
 		bubble_hash = {}
 		asset_hash = {}
	 	avail_slots = []
	 	end_of_day = from + 1.day

 		if end_of_day >= to
	 		start_date = from
	 		end_date = end_of_day  + interval
	 		reserved_assets_data = current_account.cmdb_requests.where([condition,selected_assets,end_date,start_date]).select([:from_date,:to_date,:item_id]).order([:item_id,:from_date])
	 		grouped_data = reserved_assets_data.group_by { |i| i.item_id}

	 		grouped_data.each do |asset_id,request_array|
	 			start = request_array.shift.to_date
	 			request_array.each do |req|
	 				if((req.from_date - start) >= interval)
	 					if (bubble_hash[start] && bubble_hash[start] < req.from_date) || bubble_hash[start].nil?
	 						bubble_hash[start] = req.from_date
	 						asset_hash[start] = asset_id
	 					end
	 				end
	 				start = req.to_date
	 			end
	 			if end_date > start and  (end_date - start) >= interval
	 				if (bubble_hash[start] && bubble_hash[start] < end_date) || bubble_hash[start].nil?
						bubble_hash[start] = end_date
						asset_hash[start] = asset_id
					end
	 			end
	 		end
 		else
			#drop assets which are occupied
			drop_assets = current_account.cmdb_requests.where([condition,selected_assets,to,end_of_day]).uniq.pluck(:item_id)
			selected_assets -= drop_assets
			render :json => {:availability => false} and return if selected_assets.empty?
			asset_data = conflicting_asset_requests(selected_assets, from, to, end_of_day)
			grouped_data = asset_data.group_by { |a| a.item_id}
			grouped_data.each do |asset_id,request_array|
				bubble_start = nil
				bubble_end = nil
	 			request_array.each do |req|
	 				bubble_start = req.to_date if req.to_date <= end_of_day
	 				if req.from_date >= to
	 					bubble_end = req.from_date
	 					break
	 				end
	 			end
	 			bubble_end = (to+1.day) unless bubble_end
	 			if((bubble_end - bubble_start) >= interval)
	 				if (bubble_hash[bubble_start] && bubble_hash[bubble_start] < bubble_end) || bubble_hash[bubble_start].nil?
	 					bubble_hash[bubble_start] = bubble_end
	 					asset_hash[bubble_start] = asset_id
	 				end
	 			end
	 		end
 		end

 		bubble_array = bubble_hash.sort
 		prev_to_date = nil
 		bubble_array.each do |req|
 			from_date = req[0]
 			to_date = req[0] + interval
 			if prev_to_date
 				next if prev_to_date >= req[1]
 				if req[0] < prev_to_date
 					if req[1] - prev_to_date >= interval
 						from_date = prev_to_date
 						to_date = from_date + interval
 					else
 						next
 					end
 				end
 			end
 			loop do
 				avail_slots << [[formated_date(from_date,:format => :short_day_with_month_and_time),formated_date(from_date,{:format => :short_account_date, :include_year => true}),from_date.strftime("%H:%M")],
 				[formated_date(to_date,:format => :short_day_with_month_and_time),formated_date(to_date,{:format => :short_account_date, :include_year => true}),to_date.strftime("%H:%M")],[asset_hash[req[0]]]]
 				from_date +=  Catalog::ItemConstants::MINIMUM_TIME_INTERVAL
 				to_date = from_date + interval
 				break if (to_date > req[1])
 			end
 			prev_to_date = req[1]
 		end
	 	res = {:availability => false}  if avail_slots.empty?
 		render :json => (res || {:availability => true,:values => avail_slots})
	end

	def additional_items
		requester_portal = controller_path.eql?("support/catalog/items")
		render partial: "/catalog/shared/additional_items_list",
			locals: {
				additional_items: @item.bundled_items(
					user: current_user,
					search_term: params[:term],
					exclude: params[:exclude]
				).paginate(page: params[:page] || 1, per_page: Catalog::ItemConstants.bundle_page_size),
				requester_portal: requester_portal
			}
	end

	private

  def load_item
    @item ||= begin
	  scope = current_account.catalog_items.active.visible
	  scope = scope.from_portal_workspaces if support_portal_context?
	  scope.find_by_param(params[:id])
    end
  end

	def validate_params
	   return if item_field_type_validator_valid?
	   error_message = item_field_type_validator.errors
	   respond_to do |format|
		  format.html do
		    flash[:error] = error_message
			redirect_back(fallback_location: root_path)
		  end
		  format.json { render json: { errors: error_message }, status: :unprocessable_entity }
		  format.nmobile { render json: { errors: error_message, status: :unprocessable_entity } }
	   end
	end

	def item_field_type_validator_valid?
		!controller_path.include?('support') || item_field_type_validator.valid?
	end

	def item_field_type_validator
	  @_request_item_validator ||= Support::Catalog::ItemsValidator.new(item: @item, params: params)
	end

	def load_category
		return unless params[:category_id]

		scope = current_account.catalog_categories.visible
		scope = scope.from_portal_workspaces if support_portal_context?
		@category = scope.find(params[:category_id])
	end

	def load_service_request
		@service_request = begin
			scope = current_account.tickets.request_type_tickets
			scope = scope.from_portal_workspaces if support_portal_context?
			scope.find(params[:service_request_id])
		end
	end

	def load_items
		# agent visibility for service catalog items are applied only where a new SR is being raised.
		# so the visibility_filter is defaulted to true
		args = {only_published: true, visibility_filter: true }
		args[:item_type] = Catalog::ItemConstants::NON_LOANER_TYPES if params[:format] == "nmobile" || params[:restrict_loaner]
		if workspace_scope_required?
			workspace_ids = Portal.current_or_main.workspace_display_ids
			args[:workspace_id] = workspace_ids.presence || [-1]
		end
		@items = Catalog::Item.search_item(current_account, @category, params[:search_term], args, params[:page])
	end

	def workspace_scope_required?
		Account.current.multiple_portals_itsm_enabled? && !Portal.current_or_main.all_workspaces_mapped? && support_portal_context?
	end

	def load_requested_item
		@requested_item = @service_request.requested_catalog_items.from_portal_workspaces.find(params[:requested_item_id])
	end

	def load_frequently_requested_items_for_portal
		@items = load_frequently_requested_items.from_portal_workspaces
	end

	def load_frequently_requested_items(restrict_access = false)
		@items = Catalog::Item.popular_services(5, construct_applicable_to_workspace_id(params[:applicable_to_workspace_id], restrict_access)).except(:select).includes(:category, :icon)
	end

  def construct_applicable_to_workspace_id(workspace_id, restrict_access = false)
    return construct_restricted_workspace_ids(workspace_id) if Account.current.msp_account_with_client_acl? && restrict_access && User.current&.agent?

    return [] if workspace_id.blank?
    return Workspace.all.map(&:display_id) if workspace_id.to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    [workspace_id.to_i, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
  end

  def construct_restricted_workspace_ids(workspace_id)
    permissible_workspace_ids = WorkspaceStrategies::Helpers::User.fetch('permissible_workspace_ids', User.current)
    return [0] if permissible_workspace_ids.blank?
    return [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] if workspace_id.blank?

    workspace_id = workspace_id.to_i
    return [-1] if workspace_id == -1

    workspace_ids = workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? Workspace.all.map(&:display_id) : Array.wrap(workspace_id).compact
    accessible_workspace_ids = permissible_workspace_ids.intersection(workspace_ids)
    accessible_workspace_ids << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

	def is_portal?
		!current_user.agent?
	end

	def item_access_restricted?(action)
		@service_request.resolved? || @service_request.closed? || (!action.eql?(:create) && @requested_item.item.deleted?)
	end

	def add_or_edit_requested_item_via_business_rule?(action)
		return false if item_access_restricted?(action)
		action_verify = action.eql?(:create) ? ADD_SERVICE_ITEM : EDIT_SERVICE_ITEM
		action_exist = br_action_configured?(:ticket, action_verify, @service_request.workspace_id)
		return false if (!action_exist && @service_request.approval_requested_or_approved?) || (action_exist && br_action_resticted?(@service_request, action_verify))
		true
	end

	def can_edit_requested_item?
		!( @service_request.resolved? || @requested_item.item.deleted? || (@service_request.approval_requested_or_approved? && !br_action_configured?(:ticket, EDIT_SERVICE_ITEM, @service_request.workspace_id)))
	end

    def check_ticket_permission
      invalid_emails = dropped_emails
      if invalid_emails.present?
        unless is_native_mobile?
        	flash[:notice] = t('catalog.service_request.valid_requester_err', emails: h(invalid_emails.to_sentence))
          redirect_back(fallback_location: root_url)
        else
          render :json => {:errors =>{:error =>t('catalog.service_request.invalid_emails')}} and return
        end
      end
    end

	def check_item_permission
      load_requester
      item_arr = selected_additional_items
      error = t("catalog.service_request.item_access_denied_error") if item_access_denied?(@item)
      if @item.package?
        @item.additional_items.each do |i|
          if item_arr.include?(i.id) && item_access_denied?(i)
              error = t("catalog.service_request.bundle_item_access_denied_error")
          end
        end
      end
	    if error
	    	respond_to do |format|
				format.html do
					flash[:notice] = error
					redirect_back(fallback_location: root_url)
				end
				format.json { render :json => {:status => false, :errors => error } }
			end
		end
	end

	def verify_agent_visbility
		return unless item_not_visible?(@item)
		flash[:notice] = t('flash.general.access_denied')
		redirect_to catalog_request_items_path and return
	end

	def business_rules_modules_included?
		defined? validate_business_rules && defined? init_service_request_business_rules
	end

  def validate_mandatory_attachment
    return if @item.attachment_param_valid?(params: params, mobile_request: is_native_mobile?)
    error = I18n.t('project.attachment_save_failed')
    respond_to do |format|
      format.html do
        flash[:error] = error
        redirect_back(fallback_location: root_path)
      end
      format.json { render json: { errors: error }, status: :unprocessable_entity }
      format.nmobile { render json: { errors: error, status: :unprocessable_entity } }
    end
  end

  def fetch_loaner_assets
	if Account.current.itam_powered_from_device42?
      selected_assets = Itam::Services::Cmdb::DevicesReader.new.list(build_list_loaner_device_args(@item, {location_id: params[:check_slot][:location_id]}), [:device_id])
    else
      selected_assets = asset_scope(
        product_id: @item.product_id,
        ci_type_id: @item.ci_type_id,
        location_id: params[:check_slot][:location_id],
        skip_asset_permission_check: true
      ).pluck(:config_item_id) if @item.ci_type_id?
    end
	selected_assets
  end

  def reserved_assets_for(selected_assets, from, to, condition)
    scope = current_account.cmdb_requests
    if Account.current.itam_powered_from_device42?
      scope.where([build_availability_condition, selected_assets, Itam::Cmdb::Request.cmdb_request_devices_item_type, to, from])
    else
      scope.where([condition, selected_assets, to, from])
    end.distinct.pluck(:item_id)
  end

  def build_availability_condition
    "requestable_type = 'Catalog::RequestedItem' and item_id in (?) and item_type = ? and from_date < ? && to_date > ?"
  end

  def conflicting_catalog_requests_condition
    "requestable_type = 'Catalog::RequestedItem' && item_id in (?) and item_type = ? and (to_date >= ? and to_date <= ?) ||  (from_date >= ? && from_date <= ?)"
  end

  def conflicting_asset_requests(selected_assets, from, to, end_of_day)
    scope = current_account.cmdb_requests.select([:from_date, :to_date, :item_id]).order([:item_id, :from_date])
    return scope.where([conflicting_catalog_requests_condition, selected_assets, Itam::Cmdb::Request.cmdb_request_devices_item_type, from, end_of_day, to, to + 1.day]) if Account.current.itam_powered_from_device42?

    scope.where([non_device_conflicting_requests_condition, selected_assets, from, end_of_day, to, to + 1.day])
  end

  def non_device_conflicting_requests_condition
    "requestable_type = 'Catalog::RequestedItem' AND item_id in (?) AND ((to_date >= ? AND to_date <= ?) OR (from_date >= ? AND from_date <= ?))"
  end
end