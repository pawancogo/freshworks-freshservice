# frozen_string_literal: true

module Itil::ApiTasksConcern
  extend ActiveSupport::Concern

  included do
    include Itil::ApiChildObjectHelper

    around_replica_for(actions: %i[index show])
    before_action :load_parent_meta
    before_action :load_parent_object
    before_action :build_object, only: :create
    before_action :validate_filter_params, only: :index
    before_action :load_object, :after_load_object, except: [:index, :create]
    before_action :check_params, only: :update
    before_action :check_privilege
    before_action :validate_params, only: [:create, :update]
    before_action :sanitize_params, only: [:create, :update]
    before_action :build_object, only: :create
    before_action :set_view_name, only: [:index, :show, :create, :update]
  end

  def index
    super
    render_view(Itil::ItTaskBlueprint, @items, 200, { view: @view_name, root: :tasks })
  end

  def show
    render_view(Itil::ItTaskBlueprint, @item, 200, { view: @view_name, root: :task })
  end

  def check_privilege
    return if @item and valid_assignee? and (not action.eql? :destroy)
    render_request_error(:access_denied, 403) and return if violates_ticket_tasks? # special handling for ticket-tasks
    super
  end

  def create
    assign_protected
    if @item.save
      render_view(Itil::ItTaskBlueprint, @item, 201, { view: @view_name, root: :task })
    else
      render_custom_errors(@item)
    end
  end

  def update
    if @item.update(params[cname])
      render_view(Itil::ItTaskBlueprint, @item, 200, { view: @view_name, root: :task })
    else
      render_custom_errors(@item)
    end
  end

  def destroy
    @item.update_attribute(:deleted, true)
    head 204
  end

  def restore
    @item.update_attribute(:deleted, false)
    head 204
  end

  private

  def scoper
    if private_api_index?
      (params[:status] == 'closed') ? load_data.completed_tasks : load_data.non_completed_tasks
    else
      load_data
    end
  end

  def load_data
    unless @action.eql?(:restore)
      load_tasks.where(taskable: @parent).includes(@include_array)
    else
      load_tasks.unscoped.where(account_id: current_account.id, taskable: @parent, deleted: true)
    end
  end

  def load_tasks
    current_account.itil_tasks
  end

  def set_view_name
    @view_name = private_api? ? (action.eql?(:index) ? :private_api_index : :private_api_show) : :summary
  end

  def private_api_index?
    @include_array = [:owner] if private_api?
    private_api? && action == :index
  end

  def load_object
    @item = scoper.find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def validate_params
    validation_helper Itil::ApiChildObjectConstants::Tasks, Itil::ApiTasksValidation
  end

  def sanitize_params
    sanitize_helper Itil::ApiChildObjectConstants::Tasks::SANITIZED_KEYS
  end

  def valid_assignee?
    (api_current_user.id == @item.owner_id) or (api_current_user.groups.detect { |group| group.id == @item.group_id }.present?)
  end

  def violates_ticket_tasks?
    @parent.is_a?(Helpdesk::Ticket) and !privilege?(:manage_ticket_tasks) and [:create, :update, :destroy, :restore].include? action
  end

  def assign_protected
    @item = @parent.itil_tasks.build(params[cname])
    @item.user_id = api_current_user.id
  end
end
