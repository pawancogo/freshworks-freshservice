class Helpdesk::SubscriptionsController < ApplicationController

  include ActionView::Helpers::TextHelper
  include Helpdesk::Permissible

  before_action :load_parent_ticket, :verify_permission , except: :unwatch_multiple
  before_action :set_native_mobile, only: [:create_watchers, :unwatch, :index]
  def index
    @ticket = @parent
    respond_to do |format|
      format.html do
        render :partial => "helpdesk/subscriptions/ticket_watchers"
      end
      format.nmobile do
         render :json => @ticket.subscriptions.map(&:user_id)
      end
    end 
  end

  def create_watchers
    @ticket = @parent
    if current_account.users.technicians.find_by(id: params[:user_id])
      subscription = @ticket.subscriptions.build(:user_id => params[:user_id])
      if subscription.save
        if current_user.id != subscription.user_id
          Helpdesk::WatcherNotifier.send_with_sidekiq(:notify_new_watcher,
                                               @ticket, 
                                               subscription, 
                                               "#{current_user.name}")
        end
	    respond_to do |format|
    	    format.html { head :ok }
        	format.nmobile {render :json => { :success => true }.to_json }
    	end
      else
        render :json => { :success => false } 
      end
    else
      render :json => { :success => false } 
    end
  end

  def unwatch
    user_id = params[:user_id] || current_user.id
    @ticket = @parent
    subscription = @ticket.subscriptions.find_by(user_id: user_id)
    if subscription&.destroy && current_user.id != subscription.user_id && !subscription.user.deactivated_agent?
      Helpdesk::WatcherNotifier.send_with_sidekiq(:notify_watcher_on_removal,
                                           @ticket, 
                                           subscription.user)
    end 
    respond_to do |format|
		format.nmobile { render :json => { :success => true }.to_json }
        format.js { head :ok }
        format.html {
                      flash[:notice] = t(:'flash.tickets.unwatch.unsubscribe_success') 
                      redirect_to helpdesk_ticket_path(@ticket)
                    }
    end
  end

  def unwatch_multiple
    ticket_ids = current_account.tickets.where(display_id: params[:ids]).pluck(:id)
    if Helpdesk::Subscription.tkt_watchers.where(ticket_id: ticket_ids, user_id: current_user.id).destroy_all
      flash[:notice] = render_to_string(inline: t("flash.tickets.unwatch.success", tickets: get_updated_ticket_count ))
    else
      flash[:notice] = t(:'flash.tickets.unwatch.failure')
    end
    redirect_to helpdesk_tickets_path
  end

  def unsubscribe
    unwatch
  end

  protected
    def get_updated_ticket_count
      pluralize(params[:ids].length, t('ticket_was'), t('tickets_were'))
    end

    def load_parent_ticket
      @parent = Helpdesk::Ticket.find_by_param(params[:ticket_id], current_account) 
      raise ActiveRecord::RecordNotFound unless @parent
    end

    def verify_permission
      verify_ticket_permission(@parent)
    end

end
