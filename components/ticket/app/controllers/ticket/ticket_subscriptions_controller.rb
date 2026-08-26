# frozen_string_literal: true
class Ticket::TicketSubscriptionsController < Ticket::ApplicationController
  include Ticket::TicketConcern
  include Ticket::ApiTicketHelper

  around_replica_for(actions: %i[index])
  before_action :validate_params, only: [:index, :create, :unwatch, :unwatch_multiple, :unsubscribe]
  before_action :delegator_validation, only: [:index, :create, :unwatch, :unsubscribe]
  before_action :build_object, only: [:create]
  before_action :load_objects, only: [:index]
  before_action :load_object, only: [:unwatch, :unsubscribe]
  before_action :load_objects_for, only: [:unwatch_multiple]

  UNWATCH_MULTIPLE_FIELDS = [:ids].freeze
  PERMITTABLE_FIELDS = [:user_id].freeze
  ACTION_DEPENDANT_ON_PARAMS = [:create, :unwatch, :unwatch_multiple].freeze

  def index
    @response_data = { watcher_ids: @items }
    render '/response'
  end

  def create
    @item.save!
    Helpdesk::WatcherNotifier.send_with_sidekiq(:notify_new_watcher, @parent, @item, current_user.name) if notify_watcher?
    head 204
  end

  def unwatch
    unwatch_ticket
    head 204
  end

  # will be used from bulk actions in tickets list page
  def unwatch_multiple
    SidekiqWorker.enqueue(Ticket::UnwatchMultipleWorker, ticket_ids: @items.map(&:id), user_id: current_user.id)
    render_bulk_action_response
  end

  # Will be triggered when an agent click unsubscribe in the watcher's email notification
  def unsubscribe
    unwatch_ticket
    # redirect path needs to be updated to latest ember route when this gets used from email notification
    redirect_to Rails.application.routes.url_helpers.helpdesk_ticket_path(@parent)
  end

  private

  def validate_params
    if ACTION_DEPENDANT_ON_PARAMS.include?(@action)
      validator_params = params[cname]
      validator_params.merge!({ id: params[:id] }) unless @action.eql?(:unwatch_multiple)
    else
      validator_params = params
    end
    validator_params.permit(permittable_params, ApiConstants::DEFAULT_PARAMS)
    validator_params.merge!({ action: @action.to_s })
    ticket_subscription_validator = Ticket::TicketSubscriptionValidation.new(validator_params, nil, true)
    render_errors(ticket_subscription_validator.errors, ticket_subscription_validator.error_options) and return unless ticket_subscription_validator.valid?
  end

  def permittable_params
    @action.eql?(:unwatch_multiple) ? UNWATCH_MULTIPLE_FIELDS : (ACTION_DEPENDANT_ON_PARAMS.include?(@action) ? PERMITTABLE_FIELDS : [])
  end

  def delegator_validation
    delegator_params = params[cname].merge({ id: params[:id] }) if create? || current_action?('unwatch')
    ticket_subscription_delegator = Ticket::TicketSubscriptionDelegator.new(delegator_params || params)
    render_custom_errors(ticket_subscription_delegator, true) and return unless ticket_subscription_delegator.valid?
    @parent = ticket_subscription_delegator.ticket
  end

  def build_object
    render_errors({ user_id: :user_already_subscribed }) and return if ticket_subscription(params[cname][:user_id]).present?
    @item = scoper.build(user_id: params[cname][:user_id])
  end

  def load_object
    user_id = current_action?('unwatch') ? params[cname][:user_id] : current_user.id
    @item = ticket_subscription(user_id)
    render_errors({ user_id: :user_not_subscribed }) unless @item.present?
  end

  def load_objects
    @items = scoper.map(&:user_id)
  end

  def ticket_subscription(user_id)
    scoper.find_by(user_id: user_id)
  end

  def scoper
    @parent.subscriptions
  end

  def unwatch_ticket
    @item.destroy!
    Helpdesk::WatcherNotifier.send_with_sidekiq(:notify_watcher_on_removal, @parent, @item.user) if notify_watcher?
  end

  def notify_watcher?
    current_user.id != @item.user_id && !@item.user.deactivated_agent?
  end

  def scoper_with_items_for_unwatch_multiple
    current_account.tickets.visible
  end
end
