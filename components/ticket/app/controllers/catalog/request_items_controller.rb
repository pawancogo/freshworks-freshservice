class Catalog::RequestItemsController < ApplicationController  
	include CurrencyMethods
	include Catalog::ItemApiMethods
	include BusinessRules::ExecControllerMethods
	include Admin::BusinessRulesHelper

  before_action :redirect_to_ember_url, only: [:index, :show], if: [:web_request?, -> { request.get? }], unless: [:is_native_mobile?, :sidepanel_view?, :force_legacy?]
	before_action :set_selected_tab
	before_action { |c| c.requires_feature :service_catalog }
	before_action :select_currency, only: [:show, :update_requested_item, :add_additional_items, :index, :fetch_paginated_items, :fetch_catalog_items, :additional_items]
	before_action :load_ticket_for_api, only: [:ticket_request_items]
	before_action :set_native_mobile, only: [:index, :show, :fetch_catalog_items, :purchase_order, :search_catalog_items]
	include Catalog::ItemMethods
	before_action :verify_agent_visbility, only: [:show]
	before_action :load_requester, :verify_item_permission, :validations_for_api, only: :purchase_order, if: :api_call?

  before_action(only: [:purchase_order]) do |c|
  	c.validate_business_rules(:agent, :new_form, params, nil, new_sr_for_br, false, nil, {context: :catalog_item, api_version: (api_call? && :v1), skip_description: true})
  end
  before_action(only: [:add_additional_items]) do |c|
  	c.validate_business_rules(:agent, :new_form, params, nil, @service_request, false, nil, context: :catalog_item)
  end
  before_action :handle_missing_mand_items, :handle_missing_mand_item_fields, only: [:purchase_order], if: :api_call?
  before_action :validate_custom_fields, only: [:purchase_order], if: :api_call?

  around_replica_for(actions: %i[fetch_catalog_items fetch_requested_item fetch_paginated_items index show
                               search_catalog_items paginate_searched_items find_availability additional_items
                               ticket_request_items])

	helper_method :service_request_business_rules_options

	layout :choose_layout

  def permit_cname
    return :catalog_requested_item if action.eql?(:update_requested_item)
    # this is for add_additional_items action
    :requested_item_values
  end

  def allowed_permit_action?
    action.eql?(:update_requested_item) || action.eql?(:add_additional_items)
  end

  def accessible_permit_keys
    return [requested_item_value_attributes: {}] if action.eql?(:update_requested_item)
    # this is for add_additional_items action
    params[:requested_item_values].keys.map { |key| { key.to_sym => {} } }
  end

	def index
		if params[:restrict_loaner]
			@categories = category_scope.joins("LEFT OUTER JOIN catalog_group_visibilities ON catalog_categories.id = catalog_group_visibilities.category_id
										AND catalog_categories.account_id = catalog_group_visibilities.account_id")
										.joins('join catalog_items on catalog_categories.id = catalog_items.category_id and catalog_categories.account_id = catalog_items.account_id')
										.where(['catalog_items.item_type IN (?) and catalog_items.visibility = ? and catalog_items.deleted = 0',
												Catalog::ItemConstants::NON_LOANER_TYPES, Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]])
										.select('DISTINCT(catalog_categories.id), catalog_categories.*')

			@categories = @categories.where(Catalog::UserVisibilityHelper.category_agent_vis_query(current_user)) unless current_user.admin_tasks
		else
			@categories = category_scope.visible_categories(current_user)
		end
		(params[:filter] == 'frequently_requested') ? load_frequently_requested_items(true) : load_items
		respond_to do |format|
		    format.html { }
		    format.nmobile{ 	    
		    	items_array = []	
		    	response  = {}
		    	    	
	            @items.each { |item|           
		            items_array << item.to_mob_json({:user => current_user})
	          	}

	          	response[:items] = items_array
	          	response[:categories] = @categories.collect { |c| { :id=>c.id,:name=>c.name} }.as_json
	          	render :json => response
		    }
		end
	end

	def show
		init_service_request_business_rules(:new_form, :agent, item_id: @item.id)
		@validation_expression_placeholders = @item.validation_expression_placeholders(strip: false) if Account.current.service_catalog_custom_validation?
		respond_to do |format|
			format.html {}
			format.nmobile{ 				   					    					            		        
          	   render :json => @item.to_mob_json({:user => current_user},true) 	              
	    	}
		end
	end

	def add_additional_items
		Current.add_item_key = true
		if add_or_edit_requested_item_via_business_rule?(:create)
			params[:requested_item_values].each do |item_id, values|
				requested_item_value_attributes  = values.delete(:requested_item_value_attributes)
				if values[:item_type].to_i == Catalog::ItemConstants::ITEM_TYPE[:loaner]
					values = valid_fields_hash(values)
				end
				req_item = @service_request.requested_catalog_items.build(values)
				req_item.item_id = values[:item_id]
				req_item.requested_item_value_attributes = requested_item_value_attributes
				req_item.is_parent = params[:is_parent].to_s.to_bool
				if req_item.save
					@service_request.catalog_requested_item_added = true
					if req_item.loaned?
						@service_request.set_lsr_details(req_item.from_date)
						@service_request.cmdb_requests.destroy_all # Converted from INC to LSR
					end
					@service_request.save
					render partial: '/catalog/request_items/request_item', locals: {requested_item: req_item, newly_added: true}
				else
					head :ok
				end
			end
		else
			render json: { req_item_errors: @service_request.errors.full_messages.join(',') }, status: :unprocessable_entity
		end
	end

	def ticket_request_items
		respond_to do |format|
			format.html {}
			format.json {
			 requested_items = @service_request.requested_catalog_items.includes([:requested_item_value, item: :catalog_item_fields])
			 render :json => requested_items.to_json({:except=>[:account_id, :is_parent, :stage, :item_id], :methods=> [:requested_item_values, :stage_name, :catalog_item, :item_display_id]})
			}
		end
	end

	def update_stage
		requested_item = current_account.requested_catalog_items.find(params[:requested_item_id])
		if requested_item
			update_params = {stage: params[:stage]}
			if requested_item.loaned?
				update_params.merge!({remarks: params[:cancellation_remarks]}) if params[:stage].to_i == Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]
			else
				update_params.merge!({remarks: params[:cancellation_remarks]}) if params[:stage].to_i == Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]
			end
			render :json => {success: requested_item.update(update_params)}
		end
	end

	private

  def choose_layout
    request.xhr? ? false : 'application'
  end

  def set_selected_tab
    @selected_tab = :tickets
  end

	def load_ticket_for_api
		@service_request = current_account.tickets.request_type_tickets.find_by(display_id: params[:service_request_id])
		raise ActiveRecord::RecordNotFound unless @service_request
		render json: { message: I18n.t('flash.general.access_denied') } if (!current_user.has_ticket_permission?(@service_request) || @service_request.trashed)
	end

	def redirection_url(service_request)
		helpdesk_ticket_path(service_request)
	end

	def set_department?(requested_for)
		false
	end

  	def validations_for_api
		render json: {status: false, error_code: 400, errors: @err} unless check_params
  	end

  	def check_params
		requested_item_values = params[:requested_item_values] 		
  		@err = I18n.t("catalog.service_request.item_mismatch") and return false unless requested_item_values && requested_item_values.key?(params[:id])
  		
  		item_arr = []
  		requested_item_values.each do |key,value|
  			@err =  I18n.t("catalog.service_request.include_item_id") and return false unless value[:item_id]
  			value[:selected] = "true".freeze
  			item_arr << value[:item_id].to_i
  		end
		items  = requester_accessible_items(item_arr)
  		#items = visible_items.includes(@requester.try(:customer?) ? :portal_visible_fields : :visible_fields).where(:id => item_arr)
  		@err = I18n.t("catalog.service_request.item_load") and return false unless items.to_a.size == item_arr.size

      if params[:internal_api_call] != "true" && params['requested_for'].present? && (@item.requested_for.dig('api_config').present? || @item.requested_for.dig('conditions') && JSON.parse(@item.requested_for.dig('conditions')).length != 0)
      	user_id = Account.current.user_emails.find_by(email: params['requested_for'])&.user_id
        @err = I18n.t('validation.invalid_user_email', email: params['requested_for']) and return false unless validate_value(@item.requested_for, false, user_id, true)
      end
  		params[:request_item] = nil unless @item.is_attachment_visible?
  		additional_items = fetch_additional_items
  		additional_item_ids = []
  		mandatory_item_ids = []
  		additional_items.each do |item|
  			additional_item_ids << item.id
  			mandatory_item_ids << item.id if item["mandatory"] == 1
  		end
  		@err = I18n.t("catalog.service_request.not_an_additional_item") and return false unless ((additional_item_ids & item_arr).size + 1) ==  item_arr.size

  		# handle_validation_errors will render any missing item validations after considering business rules
  		missing_mand_item_ids.concat(mandatory_item_ids - item_arr)

  		err_arr = []
  		items.each do |item|
  			values = requested_item_values[item.display_id.to_s]
  			@err =  I18n.t("catalog.service_request.item_mismatch") and return false unless values
  			item_fields = item.fetch_fields(@requester.try(:customer?))
  			mand_fields = []
  			all_fields = []
  			multiselect_fields = []
  			item_fields.each do |field| 
  				mand_fields << field.name if field.required
  				all_fields << field.name
  				multiselect_fields << field.name if field.multi_select_dropdown? || (field.multi_lookup_field? && LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] == :locations)
				all_fields.concat(field.nested_fields.map(&:name)) if field.field_type.eql? "nested_field".freeze
				if field.has_section? && values[:requested_item_value_attributes]
					next if values[:requested_item_value_attributes][field.name].blank?	
					dep_field_ids = field.fetch_opted_choice(values[:requested_item_value_attributes][field.name])
					dep_field_ids.each do |id|
						fld = (@requester.try(:customer?) ? field.fetch_portal_sec_field_with_content_field_by_id(id) : field.fetch_sec_field_with_content_field_by_id(id))
						if fld
							mand_fields << fld.name if fld.required
			  			all_fields << fld.name
							all_fields.concat(fld.nested_fields.map(&:name)) if fld.field_type.eql? "nested_field".freeze
						end
					end
				end
  			end
  			values[:quantity] = 1 unless item.is_quantity_visible?
  			values[:requested_item_value_attributes] ||= {}
  			if params[:internal_api_call].eql?("true".freeze)
  				# for freshcaller
  				values[:requested_item_value_attributes].each do|field, field_value|
  					next unless multiselect_fields.include?(field)
  					values[:requested_item_value_attributes][field] = JSON.parse(field_value)
  				end
  			else
  				ParamsHelper.convert_values_to_ids(item, values[:requested_item_value_attributes])
  			end
  			values[:requested_item_value_attributes].delete_if { |key| all_fields.exclude?(key) }
  			mand_fields.each do |field|
  				if values[:requested_item_value_attributes][field].blank?
  					# handle_validation_errors will render any missing field validations after considering business rules

  					missing_mand_item_fields[item.id.to_s] ||= []
  					missing_mand_item_fields[item.id.to_s] << field
  				end
  			end
  		end
  			true
  	end

	def requester_accessible_items(requested_item_ids)
		((requested_item_ids.size > 1) ? visible_items.permanent : visible_items).includes(associations).where(id: requested_item_ids).distinct
	end

	def associations
		@requester.try(:customer?) ? :portal_visible_fields : :visible_fields
	end

  def fetch_additional_items
    if @item.package?
      if @requester.try(:customer?)
        @item.additional_items.visible.active.visible_to_user(@requester,"catalog_items.id, catalog_additional_items.mandatory as mandatory".freeze) 
      else
        @item.additional_items.active.select("catalog_items.id, catalog_additional_items.mandatory as mandatory".freeze) 
      end
    end
  end

  def category_scope
	current_account.catalog_categories.visible
  end

  def render_business_rule_error
    respond_to do |format|
      format.html do
        case (@action || @_action_name.to_sym)
        when :purchase_order
          flash[:no_fade_error] = @br_err_msg
          redirect_back(fallback_location: root_path)
        when :add_additional_items
          render(plain: "ERROR~~~#{@br_err_msg}")
        end
      end
      format.nmobile { render json: {failure: true, errors: @br_object.errors.full_messages, business_rule_errors: @br_err_msg}, status: :unprocessable_entity }
      format.js  { render json: {errors: @br_object.errors, business_rules_errors: @br_err_msg}, status: :unprocessable_entity }
      format.json { render json: {failure: true, errors: @br_object.errors.full_messages, business_rule_errors: @br_err_msg}, status: :unprocessable_entity }
    end
  end

	def handle_missing_mand_items
		return if params[:internal_api_call].eql?("true") || missing_mand_items_post_br_validation.blank?
		render json: {
			status: false,
			error_code: 400,
			errors: I18n.t("catalog.service_request.mandatory_additional_item")
		}
	end

	def handle_missing_mand_item_fields
		return if params[:internal_api_call].eql?("true") || missing_mand_item_fields_post_br_validation.blank?
		render json: {
			status: false,
			error_code: 400,
			errors: "#{missing_mand_item_fields_post_br_validation.join(',')} is/are mandatory for an item"
		}
	end

  def missing_mand_item_fields_post_br_validation
		field_exclusions = service_request_field_unmandate_list
		field_exclusions = br_exclusion_list(field_exclusions, true)
    @_fields_post_br_reconciliation ||= missing_mand_item_fields.each_with_object([]) do |(item_id, field_list), output|
      output.concat(field_list) and next unless field_exclusions.key?(item_id)
      output.concat(field_list - field_exclusions[item_id])
    end
  end

  def missing_mand_items_post_br_validation
		br_unmandate_item_list = service_request_item_unmandate_list.concat(@_br_excluded_items || br_exclusion_list({}, false)).map(&:to_i)
  	@_items_post_br_reconciliation ||= (missing_mand_item_ids - br_unmandate_item_list)
  end

	def br_exclusion_list(field_exclusions, fields = true)
		@_br_excluded_fields, @_br_excluded_items = merge_sr_br_exc_from_form(params['br_validation_excludes'], field_exclusions)
		Rails.logger.info("BR validation exclusions #{@_br_excluded_fields} #{@_br_excluded_items}")
		fields ? @_br_excluded_fields : @_br_excluded_items
	end

  def missing_mand_item_fields
  	@_item_fields ||= {}
  end

  def missing_mand_item_ids
  	@_items ||= []
  end

  def sidepanel_view?
    params[:view].eql?('sidepanel')
  end

  def redirect_to_ember_url
    redirect_to ember_path
  end

	def force_legacy?
		params[:force_legacy]
	end

  def ember_path
    params[:action].to_sym.eql?(:index) ? Ticket::PathHelper.ember_service_request_path : "#{Ticket::PathHelper.ember_service_request_path}/#{params[:id]}"
  end

  def validate_custom_fields
    return unless params[:internal_api_call].eql?("true") && current_account.service_catalog_custom_validation?

    requested_item_values = params[:requested_item_values]
    return if requested_item_values.blank?

    validation_errors = collect_custom_field_validation_errors(requested_item_values)
    return if validation_errors.blank?

    error_message = validation_errors.map { |e| "#{e[:field]}: #{e[:message]}" }.join(', ')
    # This before_action runs only when api_call? (format.json); html/nmobile never reach here
    render json: { status: false, error_code: 400, errors: error_message, custom_validation_errors: validation_errors }, status: :unprocessable_entity
  end

  def collect_custom_field_validation_errors(requested_item_values)
    validation_errors = []
    requested_item_values.each do |item_display_id, values|
      item = current_account.catalog_items.find_by(display_id: item_display_id.to_i)
      next unless item

      custom_fields = values[:requested_item_value_attributes]
      next if custom_fields.blank?

      error_fields = process_custom_validation_for_item(item, custom_fields)
      next if error_fields.blank?

      error_fields.each do |field|
        validation_errors << {
          field: field.name,
          message: field.field_options['validation_error_message'],
          meta: { type: 'inline' }
        }
      end
    end
    validation_errors
  end

  def process_custom_validation_for_item(item, custom_fields)
    adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(item)
    FormService::Expression::Evaluators::ValidationEvaluator.call(
      adapter: adapter,
      attributes: custom_fields
    )
  end
end
