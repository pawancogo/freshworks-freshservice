class Itil::TicketsController < ApplicationController

  include CurrencyMethods
  include Itil::RelatedTicketsSearch
  include Itil::RedisKeys
  include Itil::OthersRedis
  include Mobile::ItilHelper
  include Helpdesk::Permissible
  include Itil::ItilControllerMethods
  include Project::CommonControllerMethods
  include ::Cmdb::AssetPermissionsConcern
  include BusinessRules::ExecControllerMethods
  include TpcrHelperMethods
  include BusinessRules::ModelHelper
  include ArchivalConcern

  helper Itil::ItTasksHelper
  before_action(only: [:link_problem, :unlink_problem, :list_problems]) do |c|
    c.requires_feature :itil_modules
  end

  before_action :load_ticket, :verify_permission, only: [:link_problem, :unlink_problem, :load_detach, :link_change, :unlink_change,
                                          :list_changes, :link_project, :unlink_project, :view_tab, :attach_ci, :notifications_status, :record_notifications, :drop_notifications, :replace_ci, :rhs_menu, :render_activities, :load_freshrelease_modals]
  before_action :select_currency , only: [:view_tab]
  before_action :set_native_mobile, only: [:view_tab, :attach_ci, :rhs_menu]
  before_action :load_activities, only: [:view_tab, :render_activities], if: :activity_tab?
  before_action :verfiy_access_permission, only: [:list_changes, :link_change, :unlink_change, :list_problems, :link_problem, :unlink_problem]
  before_action :set_task_parent_mod, only: [:view_tab], if: :tasks_tab?

  def list_problems
    @items = permissible_problems.latest.includes(:itil_module_status)
    render :partial => "itil/shared/link_module", :locals => { :mod => "problem", :items => @items, :filter_string => "problems_for_incident",
                                                               :destination => link_problem_itil_ticket_path(:id => params[:id]), :multiple => false}
  end

  def link_problem
    Itil::MultiAssociationService.call(base_item: @ticket, associated_items: params[:itil_item_id], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :link)
    redirect_path
  end

  def unlink_problem
    Itil::MultiAssociationService.call(base_item: @ticket, associated_items: params[:module_id], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :unlink)
    redirect_path
  end

  def list_changes
    # changes_attribute_for_getter, change_causes_attribute_for_getter
    # multi_association erm flag revisit
    other_change_display_id = @ticket.safe_send("#{get_opposite_type(params[:type]).to_s.pluralize}_attribute_for_getter", attribute_type: :display_id)
    @items = permissible_changes.visible.changes_for_incident(other_change_display_id, current_account.id).includes(:itil_module_status).all
    
    render :partial => "itil/shared/link_module", :locals => { :mod => "change",
                                                               :items => @items,
                                                               :filter_string => "changes_for_incidents|#{other_change_display_id}",
                                                               :destination => link_change_itil_ticket_path(:id => params[:id]),
                                                               :multiple => false}
  end

  def link_change
    Itil::MultiAssociationService.call(base_item: @ticket, associated_items: params[:itil_item_id], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[params[:type].singularize.to_sym], action: :link)
    redirect_path
  end

  def unlink_change
    Itil::MultiAssociationService.call(base_item: @ticket, associated_items: params[:module_id], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[params[:type].singularize.to_sym], action: :unlink)
    redirect_path
  end

  def list_projects
    items = ServiceHelpers::ServiceHandler.make_adhoc_call(list_projects_itil_ticket_path(:id => params[:id]), "GET", {:account => current_account, :user => current_user, :shard => request.env['SHARD'].shard_name}, {"check_ownership" => !current_user.privilege?(:manage_all_projects)})
    items.each {|item| item.symbolize_keys! }
    render :partial => "itil/shared/link_project", :locals => { :mod => "project",
                                                             :items => items,
                                                             :destination => link_project_itil_ticket_path(:id => params[:id]),
                                                             :multiple => false,
                                                             :filter_string => "",
                                                             :module_type => "ticket",
                                                             :module_id => params[:id].to_i }
  end

  def link_project
    @ticket.itil_ticket.project = retrieve_project params[:project_id]
    @ticket.link_project params[:project_id]
    redirect_path
  end

  def unlink_project
    @ticket.itil_ticket.project = retrieve_project @ticket.itil_ticket.project_id
    @ticket.unlink_project
    redirect_path
  end

  def load_detach
    params_type = params[:type]
    if params_type.eql?("project".freeze)
      partial = "itil/shared/detach_project_link"
      item = retrieve_project @ticket.itil_ticket.project_id
    elsif ["problem","change","change_cause"].include?(params_type)
      partial = "itil/shared/detach_module"
      item = @ticket.safe_send("list_#{params_type.pluralize}")
    end
    render :partial => partial, :locals => { :destination => destination_path(params_type),
                                                                 :item => item }
  end

  def view_tab #Ticket show page related method, tab_type is the selected tab
    init_business_rules_hidden_fields(@ticket, :agent) if requested_items_tab?
    # checking whether add/edit service item actions are configured
    @service_item_editable = br_action_configured?(:ticket, BusinessRules::Constants::ADD_SERVICE_ITEM, @ticket.workspace_id) || br_action_configured?(:ticket, BusinessRules::Constants::EDIT_SERVICE_ITEM, @ticket.workspace_id) if requested_items_tab?
    @suggested_tickets = find_suggested_tickets if (related_tickets_tab? and !(@ticket.minor_ticket?))
    @child_ticket_action_exist = br_action_configured?(:ticket, BusinessRules::Constants::ADD_CHILD_TICKET, @ticket.workspace_id) if related_tickets_tab? && !@ticket.minor_ticket?
    respond_to do |format|
        format.any(:html,:js) {
          render :partial => "/itil/shared/tabs/view_#{params[:tab_type]}"
        }
        format.nmobile{        
          handle_view_tab_api(@ticket)          
        }
    end    
  end

  def render_activities
    respond_to do |format|
      format.any(:html,:js) {
        render :partial => "/itil/shared/tabs/view_#{params[:tab_type]}_items"
      }
    end    
  end

  def attach_ci
    hsh = {:req_item => nil}
    if @ticket.loaner_service_request?
      req_item = @ticket.get_requested_loaner_item
      req_item.update(params[:helpdesk_ticket])
      hsh[:req_item] =  req_item
    else
      @ticket.update(params[:helpdesk_ticket])
    end
    respond_to do |format|
      format.js{ render(partial: "itil/shared/attach_ci", locals: {item: @ticket.reload}.merge(hsh))}
      format.nmobile { render :json => { :success => true } }
    end
  end

  def replace_ci
    req_item = @ticket.requested_catalog_items.first
    req_item.replace_ci(params[:helpdesk_ticket][:cmdb_requests_attributes]["item_ids"])
    respond_to do |format|
      format.js{ render(partial: "itil/shared/replace_ci", locals: {item: @ticket.reload,req_item: req_item})}
      format.nmobile { render :json => { :success => true } }
    end
  end

  def drop_notifications
    ttl = (24.hour-(Time.now-@ticket.created_at)).to_i.abs
    if ttl > 0
      $redis_alerts.set(SNOOZE_ALERT_NOTIFICATIONS%{:account_id => current_account.id, :ticket_id => @ticket.id}, @ticket.id)
      $redis_alerts.expire(SNOOZE_ALERT_NOTIFICATIONS%{:account_id => current_account.id, :ticket_id => @ticket.id}, ttl)
    end
    respond_to do |format|
      format.json { head :ok }
    end
  end
  
  def record_notifications
    $redis_alerts.del(SNOOZE_ALERT_NOTIFICATIONS%{:account_id => current_account.id, :ticket_id => @ticket.id})
    respond_to do |format|
      format.json { head :ok }
    end
  end

  def notifications_status
    if (!@ticket.alert? || @ticket.created_at < 24.hours.ago || @ticket.resolved? || @ticket.closed?)
      notification = -1 
    else
      notification = $redis_alerts.get(SNOOZE_ALERT_NOTIFICATIONS%{:account_id => current_account.id, :ticket_id => @ticket.id}) ? 0 : 1
    end
    respond_to do |format|
      format.json { render :json => {:notification_status => notification}}
    end
  end

  private

  def accessible_permit_keys
    [cmdb_requests_attributes: {item_ids: []}]
  end

  def allowed_permit_action?
    action_name.eql?('attach_ci')
  end

  def permit_cname
    :helpdesk_ticket
  end

  def load_archive_supported_actions
   [:view_tab , :rhs_menu]
  end

  def related_tickets_tab?
    params[:tab_type].eql? "related_tickets"
  end

  def cname
    @cname ||= controller_name.singularize
  end

  def load_ticket
    @ticket = @item = current_account.tickets.find_by(display_id: params[:id]) || fetch_archived_entity(params[:id], true, true)
    access_denied unless @ticket && current_user.has_ticket_permission?(@ticket)
  end

  def redirect_path
    redirect_to helpdesk_ticket_path(@ticket, :anchor => 'associations')
  end

  def destination_path type #Type will be change or change_cause or problem to call methods defined above
    send("unlink_#{type.include?("change") ? "change" : type}_itil_ticket_path", @ticket)
  end

  def get_opposite_type type
    type == "changes".freeze ? :change_cause : :change
  end

  def find_suggested_tickets
    search_related_tickets(@ticket)
  end

  def activity_tab?
    params[:tab_type] == 'activity'.freeze
  end

  def verify_permission
    verify_ticket_permission(@ticket)
  end

  def requested_items_tab?
    params[:tab_type].eql?('requested_items')
  end
end
