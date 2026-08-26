class Cmdb::RequestsController < ApplicationController
  helper Admin::BusinessRulesHelper
  helper Helpdesk::TicketsHelper

  before_action { |c| c.requires_feature :cmdb }
  before_action :load_ci, only: [:new_ticket, :new_change, :new_project, :new_project_task, :link_incident, :link_change]
  before_action :build_ticket, only: [:new_ticket, :apply_workspace]
  before_action :build_change, only: [:new_change]
  before_action :set_department, only: [:new_ticket, :new_change]
  before_action(only: [:new_ticket, :apply_workspace]) do |c|
    c.init_business_rules :new_form, :agent
  end
  before_action(only: [:new_change]) do |c|
    c.init_change_business_rules :new_form, :agent
  end

  def new_ticket
    @item.build_ticket_body
    render :partial => "/cmdb/items/create_new_ticket"
  end

  def new_change
    @item.build_change_body
    @item.workspace_id = Workspace.mode_based_workspace_id
    render :partial => "itil/changes/new_change", :locals => {type: "asset", redirect_to: nil, is_asset_change_creation: true}
  end

  def new_project
    render partial: "itil/shared/freshrelease_v2_project_link_modal", locals: {
        modal_id: 'assetModalTicket',
        is_new_page: false,
        is_existing_page: true,
        module_name: 'Asset',
        current_user_fr_pm_access: current_user.fr_pm_access
    }
  end

  def new_project_task
    render partial: "itil/shared/freshrelease_v2_item_link_modal", locals: {
        modal_id: 'assetModalProjectTask',
        is_new_page: false,
        is_existing_page: true,
        module_name: 'Asset',
        current_user_email: current_user.email,
        current_user_fr_pm_access: current_user.fr_pm_access
    }
  end

  def list_incidents
    items = current_account.tickets.permissible(current_user).visible.includes(:ticket_status).order(updated_at: :desc).limit(25)
    render partial: "itil/shared/link_module", locals: {
        mod: "incident",
        multiple: true,
        filter_string: "incidents_for_change|asset",
        items: items,
        destination: link_incident_cmdb_requests_path(asset_id: params[:asset_id], display_id: params[:display_id])
    }
  end

  def link_incident
    item = @config_item.first
    service_request_ids = item.cmdb_requests.includes(:requestable).where(requestable_type: Cmdb::CmdbConstants::CATALOG_REQUESTABLE_TYPE).map { |req| req.requestable.service_request&.id || req.requestable.archived_service_request&.id }
    associated_tickets = item.tickets.ids + service_request_ids
    ids_to_be_associated = params[:itil_item].reject { |item_id| associated_tickets.include? item_id.to_i }
    current_account.tickets.permissible(current_user).visible.where(id: ids_to_be_associated).each do |itil_ticket|
      itil_ticket.config_items << @config_item
      # To push cental activity to log activity
      params = itil_ticket.collect_properties_v2
      params[:central_changes][:model_changes] = {
          operation: :update,
          assets: { added: [
              {
                  id: item.display_id,
                  name: item.name
              }
            ]
          }
      }
      itil_ticket.push_to_central_v2(params)
    end
    redirect_to "/cmdb/items/#{params[:display_id]}#requests"
  end

  def list_changes
    items = current_account.itil_changes.permissible(current_user).latest.includes(:itil_module_status).order(updated_at: :desc).limit(25)
    render partial: "itil/shared/link_module", locals: {
        mod: "change",
        items: items,
        filter_string: "changes_for_problems",
        destination: link_change_cmdb_requests_path(asset_id: params[:asset_id], display_id: params[:display_id]),
        multiple: false
    }
  end

  def link_change
    item = @config_item.first
    associated_changes = item.itil_changes.ids
    unless associated_changes.include?(params[:itil_item_id]&.to_i)
      change = current_account.itil_changes.permissible(current_user).find_by(id: params[:itil_item_id])
      item.itil_changes << change
      # To push cental activity to log activity
      central_changes = { assets: { added: [
            {
                display_id: item.display_id,
                name: item.name
            }
          ]
        }
      }
      change.push_association_to_central(central_changes)
    end
    redirect_to "/cmdb/items/#{params[:display_id]}#requests"
  end

  def apply_workspace
    @item = @ticket = Account.current.tickets.new
    @item.build_tkt_and_othr_assns
    ws_params = params.dup
    custom_fields = ws_params[:helpdesk_ticket].delete(:custom_field) || {}
    ws_params[:helpdesk_ticket].merge!(custom_fields)
    @item.ticket_field_values = ws_params[:helpdesk_ticket]
    @config_item = @item.cmdb_requests.collect(&:item)
    respond_to do |format|
      format.js do
        render partial: '/helpdesk/tickets/apply_workspace', locals: { partial_name: '/cmdb/items/create_new_ticket', partial_locals: {} }
      end
    end
  end

  private

  def load_ci
    @config_item = current_account.config_items.where(id: params[:asset_id])
    (@config_item.first && current_user.has_asset_permission?(@config_item.first)) ? @config_item : raise(ActiveRecord::RecordNotFound)
  end

  def build_ticket
    @ticket = @item = current_account.tickets.new
    @item.workspace_id = action.eql?(:new_ticket) ? Workspace.mode_based_workspace_id : params.dig(:helpdesk_ticket, :workspace_id)
  end

  def build_change
    @item = current_account.itil_changes.new
    @item.workspace_id = Workspace.mode_based_workspace_id if action.eql?(:new_change)
  end

  def set_department
    if action.eql?(:new_ticket)
      @item.department_id_value = @config_item.first.department_id
    else
      @item.department_id = @config_item.first.department_id
    end
  end
end
