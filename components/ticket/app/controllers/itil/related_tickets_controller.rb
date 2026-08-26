class Itil::RelatedTicketsController < ApplicationController

	before_action { |c| c.requires_feature :related_tickets }
	include Itil::RelatedTicketsSearch
	include Ticket::TicketActions
	include Helpdesk::TagMethods
	include CloudFilesHelper
	include ::Bot::ItemMethods
	include BusinessRules::ModelHelper
	before_action :current_ticket
	before_action :build_child_ticket, only: [:show_child_overlay, :apply_workspace]
	before_action :load_child_item, only: [:child_service_request]
	before_action :suggested_tickets, only: [:search_tickets]
	before_action :ticket_to_be_associated_or_removed, only: [:associate_ticket, :remove_major_ticket, :remove_minor_ticket]
	before_action :set_native_mobile, only: [:associate_ticket, :remove_major_ticket, :remove_minor_ticket, :search_tickets, :render_minor_tickets]
	before_action :check_minor_ticket_permission, only: [:associate_ticket]
	before_action :assign_params, :build_ticket, only: [:create_child_ticket]
	before_action(only: [:create_child_ticket]) do |c|
		c.child_ticket_creation_allowed?
		c.validate_business_rules :agent, :new_form, params, :helpdesk_ticket
	end
	helper Admin::BusinessRulesHelper
	helper Helpdesk::TicketsHelper
	before_action(only: [:show_child_overlay, :apply_workspace]) do |c|
		c.init_business_rules :new_form, :agent
	end
	before_action(only: [:child_service_request]) do |c|
		c.child_ticket_creation_allowed?
		c.validate_business_rules(:agent, :new_form, params, nil, new_sr_for_br, false, nil, context: :catalog_item)
	end

  	def child_ticket_business_rule_action_configured?
			@child_ticket_action_configured ||= br_action_configured?(:ticket, ADD_CHILD_TICKET, @current_ticket.workspace_id)
	end

	def child_ticket_creation_allowed?
		brule_action_used = child_ticket_business_rule_action_configured?
		render json: { req_item_errors: I18n.t("ticket.parent_child.permission_denied") }, status: :unprocessable_entity if !brule_action_used && TicketConstants.request_ticket_type?(@current_ticket.ticket_type) && @current_ticket.approval_requested_or_approved?
		return unless brule_action_used
		render json: { req_item_errors: @current_ticket.errors.full_messages.join(',') }, status: :unprocessable_entity if br_action_resticted?(@current_ticket, ADD_CHILD_TICKET)
	end

	def associate_ticket
		#current orphan ticket being associated to another orphan ticket. Current Orphan becomes major
		if !defined?(@ticket) || (@ticket && !@ticket.spam?)
			association = @current_ticket.minor_tickets_association.build(:minor_ticket_id => @current_item_id)
			association.save!
		end
		render_minor_tickets
	end

  def build_child_ticket
    @item = @ticket = current_account.tickets.new

		@child_ticket_workspaces = @current_ticket.incident? ? Workspace.incident_enabled_workspaces : Workspace.incident_disabled_workspaces
		parent_ws = @child_ticket_workspaces.detect { |ws| ws.display_id == @current_ticket.workspace_id }
		child_ws_id =
			if action.eql?(:show_child_overlay)
				parent_ws.try(:display_id) || @child_ticket_workspaces.first.try(:display_id) || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
			else
				params.dig('child_ticket', 'workspace_id') || parent_ws.try(:display_id)
			end
    @item.workspace_id = @ticket.workspace_id = child_ws_id
  end

	def show_child_overlay
		@ticket.build_ticket_body
		render partial: "/helpdesk/tickets/child_overlay", locals: { copy_parent: params[:copy_parent].to_bool }
	end

	def copy_parent_data
  		result_json = {}
  		h = {:agent => :responder_id, :department => :department_id, :group => :group_id, :description => :description_html}
  		current_portal.ticket_fields_with_nested_fields([:custom_dropdown], @current_ticket.workspace).each do |field|
  			name = h.key?(field.name.to_sym) ? h[field.name.to_sym] : field.name
			if field.field_type != 'custom_content'
				val = field.name.eql?("requester") ? @current_ticket.from_email : @current_ticket.field_value(name.to_s)
				result_json[name] = { val: val, dom_type: field.dom_type }
			end
  			result_json[name].merge!(requester_id: @current_ticket.requester.id) if field.name.eql?("requester")

  			nested = Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
  			if Account.current.component_pagination? && (field.field_type.to_sym == :custom_dropdown || nested)
  				parent_picklist = fetch_parent_picklist_details(field,1,result_json[name],field.field_type.to_sym) 
  			end
  			if nested
  				field.nested_levels.each do |level|
  					name = level[:name]
  					nested_value = field.is_default_field? ? @current_ticket.send(name) : @current_ticket.all_custom_fields_values[name]
  					result_json[name] = { val: nested_value, dom_type: field.dom_type }
  					parent_picklist = fetch_parent_picklist_details(level,level[:level],result_json[name],nil,parent_picklist) if parent_picklist
  				end
  			end
  		end
  		result_json['workspace_id'] = {val: @current_ticket.workspace_id, dom_type: 'dropdown' }
  		result_json["tags"] = { :val => @current_ticket.tags.map(&:name), :dom_type => "tags" }

  		associated_cis = @current_ticket.config_items.map{|ci| {:val => ci.name, :ci_id => ci.id} if ci.is_active? }
  		result_json["cmdb_config_item_user"] = { :val => associated_cis, :dom_type => "text" }
		result_json["cc_emails"] = { :val => (@current_ticket.cc_email ? @current_ticket.cc_email[:cc_emails] : []), :dom_type => "cc_emails" }
		create_child_tkt_attachments
		respond_to do |format|
			format.js { render partial: "/helpdesk/tickets/copy_parent_form", locals: {ticket_type: :child_ticket, result_json: result_json} }
  		end
	end

	def create_child_ticket
		email = params[:helpdesk_ticket][:email]
		fetch_user = UserEmail.user_for_email(email)
		if fetch_user && fetch_user.deleted
			head :ok
		else
			if create_the_ticket
				associate_attachments(@ticket, params)
				create_tags(params[:helpdesk][:tags], @ticket) unless params[:helpdesk].blank? or params[:helpdesk][:tags].nil?
				ticket_to_be_associated_or_removed
				associate_ticket
			else
				render body: "ERROR~~~" + (@ticket.errors[:closure_rules].present? ?	t("closure_rules.ticket_errors.create_child_ticket") : @ticket.errors.full_messages.to_sentence)
			end
		end
	end

	def child_service_request
		load_requester
		if @requester && @requester.deleted
			head :ok, status: 204
		else
			if order_placed
				association = @current_ticket.minor_tickets_association.build(:minor_ticket_id => @service_request[:id])
				association.save!
				render_minor_tickets
			else
				render json: { req_item_errors: @service_request.errors.full_messages.join(',') }, status: 422
			end
		end
	end

	def create_child_tkt_attachments
		@child_tkt_attachments = {}
		@child_tkt_cloud_attachments = {}
		@failed_attachments = ""
		@current_ticket.attachments.each do |attached|
			child_tkt_attachment = create_child_attachment(attached)
			unless child_tkt_attachment.nil?
			 @child_tkt_attachments[child_tkt_attachment.id] = child_tkt_attachment
			else
			  @failed_attachments += attached.content_file_name
			end
		end
		@current_ticket.cloud_files.each do |cloud_file|
			child_tkt_cloud_attachment = create_child_cloud_attachment(cloud_file)
			unless child_tkt_cloud_attachment.nil?
			  @child_tkt_cloud_attachments[child_tkt_cloud_attachment.id] = child_tkt_cloud_attachment
			else
			  @failed_attachments += cloud_file.filename
			end
		end	
	end

	def remove_major_ticket #remove major ticket from current minor ticket
		remove_association true
		suggested_tickets
		render_results
	end

	def remove_minor_ticket #remove minor ticket from current major
		remove_association
		suggested_tickets
		render_results(false)
	end

	def search_tickets
		render_search_results
	end

  def apply_workspace
    @ticket.build_tkt_and_othr_assns
    @ticket.ticket_field_values = params[:child_ticket]
    respond_to do |format|
      format.js do
        render partial: '/helpdesk/tickets/apply_workspace', locals: { partial_name: '/helpdesk/tickets/child_overlay', partial_locals: {copy_parent: params[:copy_parent] } }
      end
    end
  end

	private

	def render_results major=true
		respond_to do |format|
			format.any(:html, :js){
				if(major)
					render partial: "/itil/shared/tabs/view_minor_tickets", locals: {minor_tickets: [],
					ticket_subject: @current_ticket.subject, suggested_tickets: @suggested_tickets, parent_ticket: @current_ticket, child_ticket_action_exist: child_ticket_business_rule_action_configured?}
				else 
					render :partial => "/itil/shared/tabs/view_related_search_results", :locals => {:suggested_tickets  => @suggested_tickets}
				end
			}
			format.nmobile { render :json => {:success => true} }
		end
	end

	def render_search_results 
		respond_to do |format|
			format.any(:html, :js){				
				render :partial => "/itil/shared/tabs/view_related_search_results", :locals => {:suggested_tickets  => @suggested_tickets}				
			}
			format.nmobile{				
				render :json => {:results => @suggested_tickets.map(&:to_mob_json_index) }				
			}
		end
	end

	def suggested_tickets	
		@suggested_tickets = search_related_tickets(@current_ticket,params[:search_term])
	end

	def ticket_to_be_associated_or_removed
		@current_item_id = params[:ticket_to_be_associated] || params[:ticket_to_be_removed] || @ticket.id
	end

	def current_ticket
		# TODO - Need to have a check if it is an SR/Incident. To avoid childs getting added incorrectly.
		@current_ticket = current_account.tickets.find_by(display_id: params[:id])
	end

	def remove_association is_minor=false
		is_minor ? @current_ticket.major_tickets_association.try(:destroy) : @current_ticket.minor_tickets_association.where(minor_ticket_id: @current_item_id).first.try(:destroy) 
		# True ? current_ticket_is_minor. destroy major : #current ticket is major. destroy only one minor
	end


	def create_child_attachment(attached)
	   	child_attachment = current_account.attachments.standalone.build(attached.slice(:content,:content_file_name,:content_content_type,:content_file_size,:content_updated_at,:account_id))
	   	child_attachment.save ? child_attachment : nil
	end
	
	def create_child_cloud_attachment(cloud_file)
		child_cloud_attachment = current_account.cloud_files.standalone.build(cloud_file.slice(:url,:filename,:application_id))
		child_cloud_attachment.save ? child_cloud_attachment : nil
	end

	def load_child_item
		# TODO - In case of API changes, we need to have an item_id here.
		@item ||= current_account.catalog_items.active.visible.find_by_param(params[:requested_item_values].keys[0])
	end

	def render_minor_tickets
		status_hash = Helpdesk::TicketStatus.status_names_by_key(@current_ticket.account)
		respond_to do |format|
			format.any(:html, :js){
				render partial: "itil/shared/tabs/view_minor_tickets_list",
							 locals: {
									 minor_tickets: @current_ticket.minor_tickets.includes([:requester, :responder])
																			.order("helpdesk_major_minor_tickets.id DESC"), #sorting based on id ensures that the last associated child is shown first.
									 status_hash: status_hash, parent_ticket: @current_ticket
							 }
			}
			format.nmobile {render :json => {:success => true}}
		end
	end

	def fetch_parent_picklist_details(field,level,field_details,field_type,parent_picklist=nil)
		return if field_details[:val].blank?
		if level == 1
			parent_picklists = field_type.eql?(:default_category) ? Account.current.category_field_choices([:sub_picklist_values]) : field.level1_choices
	        parent_picklist = parent_picklists.detect { |picklist| picklist.value.eql?(field_details[:val]) }
	        field_details[:picklist_id] = parent_picklist&.id
	        field_details[:child_exist] = parent_picklist&.sub_picklist_values.present? unless field_type == :custom_dropdown
	        parent_picklist
	    elsif parent_picklist
	    	if level == 2
	    		picklist = parent_picklist.sub_picklist_values.detect { |picklist| picklist.value.eql?(field_details[:val]) } if parent_picklist
	    		field_details.merge!({picklist_id: picklist&.id , child_exist: picklist&.item_picklist_values.present?})
	    	else
	    		picklist = parent_picklist.item_picklist_values.detect { |picklist| picklist.value.eql?(field_details[:val]) } if parent_picklist
	    		field_details.merge!({picklist_id: picklist&.id}) 
	    	end
	    	picklist
	    end
	end

	# Moving this to before action, since business rules expects params of helpdesk_ticket.
	def assign_params
		params[:helpdesk_ticket] = params[:child_ticket]
		@attachments = params[:helpdesk_ticket].delete(:attachments)
	end

	def render_business_rule_error
	  render body: "ERROR~~~" + @br_err_msg
	end

	def check_minor_ticket_permission
		minor_ticket = current_account.tickets.find_by(id: @current_item_id)
		access_denied unless current_user.has_ticket_permission?(minor_ticket)
	end
end
