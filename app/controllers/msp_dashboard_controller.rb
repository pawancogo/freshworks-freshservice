class MspDashboardController < ApplicationController
  before_action :redirect_to_dashboard, unless: :multi_account_msp_enabled?
	def index
   render layout: "msp_dashboard"
	end

  def accounts
    msp_org_accounts = current_account.organisation.org_accounts
    msp_account_details = []
    user_email = current_user.email
    Account.reset_current_account
    msp_org_accounts.each do |msp_org_account|
      begin
        execute_on_peer_account(msp_org_account.account_id) do
           acc = Account.fetch_by_id(msp_org_account.account_id)&.make_current
           next if acc.freshid_org_v2_enabled? && !acc.features_included?(:multi_account_msp)
            if acc.technicians.where(email: user_email).exists?
              acc_main_portal = acc.main_portal_from_cache
              msp_acct_details = { full_domain: acc.full_domain, name: acc_main_portal.name,
                                   logo_url: acc_main_portal.logo_url_from_cache, url: helpdesk_formatted_dashboard_url(host: acc.host) }
              msp_account_details << msp_acct_details
            end
        end
      rescue Exception => e
        Rails.logger.error "Exception occured while fetching account #{msp_org_account.inspect} #{e.message}"
      ensure
        Account.reset_current
      end
    end
    render json: msp_account_details 
  end

  def summary
    user_email = current_user.email
    Account.reset_current_account
    execute_on_peer_account(params[:domain]) do
      begin
        acc = Account.fetch_by_full_domain(params[:domain]).make_current
          usr = acc.technicians.where(email: user_email).first
          render json: {
            tickets: {
              overdue: filter_count(:overdue, acc, usr),
              open: filter_count(:open, acc, usr),
              due_today: filter_count(:due_today, acc, usr),
              unassigned: filter_count(:new, acc, usr),
              breached_first_response_sla: filter_count(:fr_overdue, acc, usr)
            }
          }
      ensure
        Account.reset_current
      end
    end
  end

  
  private

    def execute_on_peer_account(shard_key,slave = true, &block)
      Sharding.select_shard_of(shard_key) do
        slave ? Sharding.run_on_replica { yield } : yield
      end
    end

  	def filter_count(selector, acc, usr)
  		filter = ::Ticket::TicketsFilter.filter_records(selector, usr, acc.tickets.permissible(usr))
      { count: filter.unresolved.count, url: Ticket::PathHelper.url_for_msp_dashboard(acc, selector) }
  	end

    def redirect_to_dashboard
       redirect_to helpdesk_formatted_dashboard_url
    end
end
