class Itil::ApprovalsController < ApplicationController
  
  include Itil::ApprovalHelperMethods
  include ArchivalConcern

  before_action :set_current_account_as_tenant
  before_action :load_parent, except: [:resend_approval, :cancel_approval, :approval_content]
  before_action :load_approval, only: [:resend_approval, :cancel_approval, :approval_content]
  before_action :validate_access, only: [:cancel_approval, :resend_approval, :send_approval_email]
  before_action :verify_parent_item_permission, only: [:resend_approval, :cancel_approval, :approval_content, :service_request_approval, :index]
  before_action :set_native_mobile, except: :update_approvals_on_close

  def index  
      approvals = []
      approvals = @item.approvals.includes(:member) if @item
    
      respond_to do |format|
        format.nmobile  {        
          approvals_array = []
          approvals.each do |approval|
            approvals_array << approval.to_mob_json
          end
          render json:  { approvals: approvals_array, service_request_approval_template: @item.workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL).agent_template.to_s}
        }
      end
  end

  def approval_content
    approval_content = get_approval_content

    respond_to do |format|
      format.json { render json: approval_content }
    end

  end

  def get_group_members
    group_members =[]
    cab_members = current_account.cabs.find(params[:cab_id]).agents
    triggerable = triggerable_approval_level(@item)
    selected_members = @item.get_nth_level_approvals(triggerable).map(&:member_id)
    cab_members.each do |agent|
      group_members << {:name => agent.name, :id => agent.id, :selected => selected_members.include?(agent.id), :email => agent.email}
    end
    respond_to do |format|
      format.json  { render :json => group_members }
      format.nmobile  { render json: { group_members: group_members } }
    end
  end

  def get_service_owners
    selected_members = []
    selected_members = get_level_approvals(@item).select { |a| a.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }.map(&:member_id) if @item.approvals.present?
    service_owners = {}
    @item.config_service_items.includes(:agent).each do |item|
      agent = item.agent
      service_owners[agent.id] = { name: agent.name, id: agent.id, selected: selected_members.include?(agent.id), email: agent.email } if agent
    end
    respond_to do |format|
      format.json  { render json: service_owners.values }
      format.nmobile  { render json: { service_owners: service_owners.values } }
    end
  end

  def send_approval_email
    if @item.approval_locked?
      field_name = Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG[:new_approval][0]
      handle_response(false,:send_approval_email,I18n.t("change_lifecycle.frozen_field_error", field: I18n.t(field_name)))
    elsif params[:member_list].length > 0
      notified_approvers =  params[:member_list].map(&:to_i)
      if !notified_approvers.empty?
        members = handle_approval(notified_approvers, params[:approval_type].to_i)
        Itil::Notifier.send_with_sidekiq(:notify_change_agent_on_cab_submit, EmailNotification::SUBMIT_CHANGE_TO_CAB,
                                  @item, members) if @item.owner
        @item.remove_instance_variable(:@approval_level)
        @item.reload
        get_approver_response_details(@item)
      end
      handle_response(true)
    else
      handle_response(false)
    end
  end

  def service_request_approval
    if (params[:approval][:notified_to].length > 0) && @item.service_request?
      notified_approvers =  params[:approval][:notified_to].map(&:to_i)
      if !(privilege?(:view_admin) && privilege?(:admin_tasks)) && notified_approvers.include?(current_user.id) && current_account.block_self_approvals?
        notified_approvers.delete(current_user.id)
      end
      if !notified_approvers.empty?
        members = handle_approval(notified_approvers, params[:approval][:approval_type].to_i)
        @item.remove_instance_variable(:@approval_level)
        @item.reload
        get_approver_response_details(@item)
      end
      respond_to do |format|
        format.js { render :partial => "itil/public/approvals/send_approval", :locals => {:action => "edit"} }
        format.nmobile { render :json => {:success => true}}
        format.json { render :json => {:success => true}}
      end      
    else
      respond_to do |format|
        format.js { head :ok }
        format.nmobile { render :json => {:success => false} }
        format.json { render :json => {:success => false} }
      end  
    end
  end

  def update_approvals_on_close
    if @item
      render :partial => "itil/public/approvals/send_approval", :locals => {:action => "change"}
    else
      head :ok
    end
  end

  def resend_approval
    status = @approval.send_reminder

    respond_to do |format|
      format.nmobile {         
        if status 
          render json: { success: true , updated_at: @approval.updated_at }
        else 
          render json: { success: false }
        end
      }  
      format.js { head :ok }
    end 
  end

  def cancel_approval 
    status = @approval.cancel!
    get_approver_response_details(@approval.approvable)
     respond_to do |format|
      format.nmobile { 
        if status 
          render :json => {:success => true ,:approval_status => @approval.approval_status, :updated_at => @approval.updated_at  }
        else 
          render :json => {:success => false }
        end
      }
      format.js { render :partial => "itil/public/approvals/send_approval", :locals => {:action => "cancel"} }
    end                   
  end

  private

  def load_approval
    @approval = current_account.approvals.find(params[:id])
  end

  def validate_access
    parent = get_parent
    required_privilege = get_required_privilege(parent)
    if action == :send_approval_email
      check_send_approval_email_privilege(parent, required_privilege)
    else
      check_approval_update_actions_privilege(parent, required_privilege)
    end
  end

  def get_parent
    (action == :send_approval_email) ? @item : @approval.approvable
  end

  def get_required_privilege(parent)
    parent.is_a?(Itil::Change) ? :edit_changes : :edit_ticket_properties
  end

  def check_send_approval_email_privilege(parent, privilege_name)
    access_denied unless privilege?(privilege_name, options: { workspace_id: parent.workspace_id })
  end

  def check_approval_update_actions_privilege(parent, privilege_name)
    is_agent, user_id = current_user.present? ? [current_user.agent?, current_user.id] : [false, nil]
    should_allow_access = is_agent && @approval.approval_requested? && !@approval.member_id.eql?(user_id) && privilege?(privilege_name, parent)
    should_allow_access = user_id.eql?(@approval.user_id) || @approval.cancelled_by?(current_user) if action.eql?(:cancel_approval) && should_allow_access
    access_denied unless should_allow_access
  end

  def handle_response(success, action = "edit",message = nil)
    respond_to do |format|
      format.js {
        return head :ok unless success
        render :partial => "itil/public/approvals/send_approval", :locals => {:action => action}
      }
      format.nmobile {
        return render json: {success: false} unless success
        render json: {success: true}
      }
      format.json {
        response = {success: success}
        response[:error] = message unless success
        render json: response
      }
    end
  end

  def load_parent
    type_name = params[:type]
    if type_name.eql?("ticket".freeze) || type_name.eql?("tickets".freeze) #Handled for tickets type too, sent by older version of mobile apps
      @item = current_account.tickets.find_by(display_id: params[:id]) || fetch_archived_entity(params[:id], true, true)
    elsif params[:type].eql?("itil_change".freeze)
      @item = current_account.itil_changes.find_by(display_id: params[:id])
    else
      render json: {error: "#{t('unsupported_type')} - #{["ticket", "itil_change"].join(',')}"}, status: :bad_request and return
    end
  end

  def verify_parent_item_permission
    parent_item = @approval.present? ? @approval.approvable : @item
    access_denied if parent_item.is_a?(Helpdesk::Ticket) && !current_user.has_ticket_permission?(parent_item)
  end

  def set_current_account_as_tenant
    ActsAsTenant.current_tenant = current_account
  end
end
