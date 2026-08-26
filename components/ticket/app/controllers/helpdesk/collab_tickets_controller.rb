class Helpdesk::CollabTicketsController < ApplicationController

  before_action :check_feature
  before_action :load_or_show_error, :verify_permission, only: [:notify, :convo_token]

  def notify
    if params[:metadata].present?
      SidekiqWorker.enqueue(CollabIrisNotificationWorker, iris_notification_hash)
      head :ok
    else
      head :bad_request
    end
  end

  def convo_token
    render json: {convo_token: Ticket::Collaboration.new.convo_token(params[:id])}
  end

  private

    def iris_notification_hash
      {
        :account_id => current_account.id, 
        :metadata => params[:notify_owner] ? { :hk_notify => JSON.parse(params[:metadata][:hk_notify]), :sid => params[:sid] } : JSON.parse(params[:metadata]),
        :ticket_display_id => @ticket.display_id,
        :ticket_url => helpdesk_ticket_url(@ticket),
        :convo_msg => params[:body],
        :notify_owner => params[:notify_owner] || false, 
        :mid => params[:mid],
        :updated_at => Time.zone.now
      }
    end

    def load_or_show_error
      @item = @ticket = current_account.tickets.find_by(display_id: params[:id])
      @item || raise(ActiveRecord::RecordNotFound)
    end

    def verify_permission
      head :forbidden unless current_user && current_user.has_ticket_permission?(@ticket)
    end

    def check_feature
      unless current_account.collaboration_enabled?
        pjax_safe_redirect_to_tickets
      end
    end

    def pjax_safe_redirect_to_tickets
      redirect_params = {}
      redirect_params[:pjax_redirect] = true if request.headers['X-PJAX']
      redirect_to helpdesk_tickets_url(redirect_params)
    end
end