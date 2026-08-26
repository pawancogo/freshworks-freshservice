class Helpdesk::BulkTicketActionsController < ApplicationController
  include ActionView::Helpers::TextHelper
  include ParserUtil
  include HelpdeskControllerMethods
  include Helpdesk::TagMethods
  include TicketFieldsValidation
  include ClosureRulesUtil
  include TpcrHelperMethods
  include BusinessRules::ExecControllerMethods

  before_action :filter_edit_privileged_param_ids, only: :update_multiple
  before_action :check_item_count, only: [:update_multiple, :execute_scenario]
  before_action :load_items_for_update, only: :update_multiple


  def update_multiple
    bulk_failed_items_hash = { invalid_mandatory_fields_tkts: [], invalid_agent_group_items: [], invalid_closure_rules_tkts: [], invalid_agent: [], invalid_business_rules_tkts: [], unprivileged_tickets: @unprivileged_ids }
    slice_helpdesk_ticket_keys unless params[nscname].blank?
    #check for deactive agent
    user_id = params[nscname][:responder_id] if params[nscname]
    if user_id
      invalid_responder = current_account.deactivated_agents_from_cache.detect { |agent| agent.user_id ==  user_id.to_i }.present? 
    end
    if params[:helpdesk_ticket] || (params[:helpdesk] && params[:helpdesk][:tags])
      @items.each do |ticket|
        flag = true
        # business rules take precedence over mandatory validations
        validate_business_rules(:agent, :edit_form, params, nscname, ticket, false, nil, {render: false})
        params[nscname].each do |key,value|
          ticket.send("#{key}=", value) if !value.blank?
        end
        flag = mandatory_fields_validation(ticket)
        business_rules_err_flag = ticket.errors[:business_rules].present? if flag
        closure_rules_validation(ticket) if flag
        closure_rules_flag = ticket.errors[:closure_rules].present?
        if !flag
          bulk_failed_items_hash[:invalid_mandatory_fields_tkts] << ticket.display_id
        elsif business_rules_err_flag
          bulk_failed_items_hash[:invalid_business_rules_tkts] << ticket.display_id
        elsif closure_rules_flag
          bulk_failed_items_hash[:invalid_closure_rules_tkts] << ticket.display_id
        elsif invalid_responder
          bulk_failed_items_hash[:invalid_agent] << ticket.display_id
        elsif params[nscname]
          if params[nscname][:group_id] || params[nscname][:responder_id]
            #validate agent-group combination only if either group or agent is updated
            if ticket.group_id && ticket.responder_id 
            	bulk_failed_items_hash[:invalid_agent_group_items] << ticket.display_id unless valid_agent_group_combination?(ticket)
            end
	      	end
	      end
      end
    end

    valid_ticket_ids = @items.map(&:display_id) - bulk_failed_items_hash.values.flatten

    if (bulk_reply = ( privilege?(:reply_ticket) and reply_content.present? )) || valid_ticket_ids.present?
      tags = params[:helpdesk][:tags] unless params[:helpdesk].blank? or params[:helpdesk][:tags].nil?
      enqueue_worker(valid_ticket_ids, tags, bulk_reply)
    end
    
    set_failed_items_flash(@items.length, "failed_tickets_bulk_update", bulk_failed_items_hash)
    redirect_to helpdesk_tickets_path
  end

  def execute_scenario
    va_rule = current_account.scn_automations.find(params[:scenario_id])
    if va_rule.visible_to_me?
      SidekiqWorker.enqueue(ScenarioBulkExecution, params: params, current_user_id: User.current.id)
      respond_to do |format|
      format.js {     
        flash[:notice] = render_to_string(:partial => '/helpdesk/tickets/execute_scenario_notice',
                                              :locals => { :actions_executed => nil, :rule_name => va_rule.name }).html_safe
      }
      end
    else
      flash[:warning] = I18n.t("admin.automations.failure")
    end
    render  "/helpdesk/tickets/execute_scenario", layout: false
  end

  protected  

    def load_items_for_update
      to_include = params[nscname] && (params[nscname].key?(:responder_id) || params[nscname].key?(:group_id)) ? {group: :agent_groups} : "" 
      @items = scoper.permissible(current_user).includes(to_include).where(display_id:params[:ids]) if params[:ids]
      @items = @items.includes(:responder) if @items && params[nscname]&.key?(:status) && RESOLVED_STATUSES.exclude?(params[nscname][:status].to_i)
    end

    def check_item_count
      if params[:ids].length > 30
        flash_msg_action = params[:action].eql?("execute_scenario".freeze) ? :scenario : :action
        flash[:notice] = t("helpdesk.flash.bulk_#{flash_msg_action}_limit")
        redirect_to helpdesk_tickets_path
      end
    end

    def reply_content
      params[:helpdesk_note][:note_body_attributes] ? 
        params[:helpdesk_note][:note_body_attributes][:body_html] : nil
    end

    #def check_attachments method removed as params[:helpdesk_note][:attachments] never received as on Oct 16, 2019

    def load_by_param(id)
      current_account.tickets.find_by_param(id,current_account)
    end

    # :nocov:
    # This method is not being called from anywhere
    def total_attachment_size
      Rails.logger.info "bd_logs_for_no_coverage total_attachment_size method called in bulk_ticket_actions_controller.rb"
      (params[:helpdesk_note][:attachments] || []).collect{ |a| a['resource'].size }.sum
    end
    # :nocov:

    # :nocov:
    # This method is not being called from anywhere
    def save_attachments
      Rails.logger.info "bd_logs_for_no_coverage save_attachments method called in bulk_ticket_actions_controller.rb"
      saved_attachments = []
      (params[:helpdesk_note][:attachments] || []).each do |a|
        attached = current_account.attachments.build({
                      :content => a[:resource], 
                      :attachable_type => "Account", :attachable_id => current_account.id
                    })
        if attached.save
          saved_attachments << attached.id 
        else
          Rails.logger.error "Could not save the file :: #{a[:resource].inspect}"
        end
      end
      params[:helpdesk_note][:attachments] = saved_attachments
    end
    # :nocov:

    def cname
      @cname ||= 'tickets'
    end

    def nscname
      'helpdesk_ticket'
    end

    def slice_helpdesk_ticket_keys
      params[nscname].slice!(*(TicketConstants::DEFAULT_FIELDS - ["helpdesk_tags.name"]))
      params[nscname].reject! { |k, v|  v.blank? && !(k.eql?('sub_category') || k.eql?('item_category')) } # if category alone is changed we need to nullify sub_caetgory and item_category.
      if !params[nscname][:custom_field].blank?
        custom_field_keys = []
        # ticket field name and flexifield_alias will be same
        current_account.all_ticket_custom_fields.each do |field|
          custom_field_keys << field.name if field.dom_type.eql?("dropdown_blank")
        end
        params[nscname][:custom_field].slice!(*custom_field_keys)
      end
    end

    def enqueue_worker(ids, tags, bulk_reply)
      SidekiqWorker.enqueue(
        Ticket::BulkTicketActions,
        ticket_ids: ids,
        ticket_params: params[:helpdesk_ticket],
        reply_params: params_for_reply(bulk_reply),
        bulk_reply: bulk_reply,
        tags: tags,
        disable_notification: false,
        action: :update_multiple
      )
    end

    def params_for_reply(can_bulk_reply)
      return unless can_bulk_reply
      {
        body: params.dig(:helpdesk_note, :note_body_attributes, :body_html),
        source: params.dig(:helpdesk_note, :source),
        user_id: params.dig(:helpdesk_note, :user_id),
        private: params.dig(:helpdesk_note, :private),
        attachments: params.select { |key| params.keys.grep(/_file/).include?(key) unless key.eql?('cloud_file_attachments') }.values,
        shared_attachments: params[:shared_attachments],
        cloud_file_attachments: params[:cloud_file_attachments]
      }
    end
end

