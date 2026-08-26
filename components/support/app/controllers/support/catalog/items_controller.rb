class Support::Catalog::ItemsController < SupportController

	include CurrencyMethods
	before_action :handle_freddy_trace_id, only: [:show]
	before_action :require_user_login

	before_action { |c| c.requires_feature :service_catalog }
	include Catalog::ItemMethods #including it here as verify_item_permission need @item
	include BusinessRules::ExecControllerMethods
	include Admin::BusinessRulesHelper

	before_action :verify_item_permission, only: [:show, :find_availability, :additional_items]

	before_action :select_currency, only: [:index, :show, :fetch_catalog_items, :fetch_paginated_items, :search_catalog_items, :paginate_searched_items, :additional_items], unless: :is_native_mobile?

	before_action :set_native_mobile, only: [:index, :show, :fetch_catalog_items, :purchase_order, :search_catalog_items]

	before_action(only: [:purchase_order]) do |c|
		c.validate_business_rules(:requester, :new_form, params, nil, new_sr_for_br, false, nil, {context: :catalog_item, skip_description: true })
	end

  around_replica_for(actions: %i[fetch_catalog_items fetch_paginated_items
                               search_catalog_items paginate_searched_items find_availability additional_items])

  def index
    @categories = current_account.catalog_categories.visible.from_portal_workspaces.visible_categories(current_user)
    (params[:filter] == 'frequently_requested') ? load_frequently_requested_items_for_portal : load_items
    respond_to do |format|
      format.html { set_portal_page :catalog_items }
      format.nmobile do
        response, items_json = {}, []
        @items.each do |item|
          items_json << item.to_mob_json({ user: current_user })
        end
        response[:items] = items_json
        response[:categories] = @categories.collect { |c| { id: c.id, name: c.name } }
        render json: response
      end
    end
  end

	def show
		init_service_request_business_rules(:new_form, :requester, item_id: @item.id)
		set_freddy_feedback_params
		respond_to do |format|
			format.html { set_portal_page :catalog_item}
			format.nmobile do
				item_info = @item.to_mob_json({user: current_user}, true)
				item_info.merge!(cc_info)
				render json: item_info
	    	end
		end
	end

	private

	# TODO Revisit when default fields are supported in workspace level.
	def cc_info
		{cc_info: current_account.ticket_fields_from_cache.detect { |field| field.field_type.eql?("default_requester") }.field_options}
	end

	def handle_freddy_trace_id
		return unless params[:trace_id]
		ServiceBot::Freddy::Feedback.new(trace_id: params[:trace_id], property: 'browse_service_catalog_clicked', params: params).call
	end

	def redirection_url(service_request)
		support_ticket_path(service_request)
	end

	def verify_item_permission
		redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE), flash[:warning] => t('flash.general.access_denied') ) if item_not_visible?(@item)
	end

	def set_department?(requested_for)
		!current_portal.main_portal && !requested_for.agent? && requested_for.departments.blank? 
	end

	def require_user_login
  		access_denied unless current_user
	end

	def set_freddy_feedback_params
		@freddy_trace_id = params[:trace_id]
		@feedback_type = params[:feedback_type]
	end

  def render_business_rule_error
    respond_to do |format|
      format.html do
        if (@action || @_action_name.to_sym) == :purchase_order
        	flash[:error] = @br_err_msg
        	redirect_back(fallback_location: root_path)
        end
      end
      format.nmobile { render json: {failure: true, errors: @br_object.errors.full_messages, business_rule_errors: @br_err_msg}, status: :unprocessable_entity }
      format.js  { render json: {errors: @br_object.errors, business_rules_errors: @br_err_msg}, status: :unprocessable_entity }
      format.json { render json: {failure: true, errors: @br_object.errors.full_messages, business_rule_errors: @br_err_msg}, status: :unprocessable_entity }
    end
  end
end
