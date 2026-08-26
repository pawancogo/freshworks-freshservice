# frozen_string_literal: true
module Fdadmin::Subscription::EventsControllerMethods
  def generate_csv(events_id)
    CSVBridge.generate do |csv|
      csv << csv_columns
      events_id.each do |event_id|
        Sharding.run_on_all_replicas do
          event = SubscriptionEvent.find_by(id: event_id)
          csv << account_details(event).concat(subscription_info(event)) unless event.blank?
        end
      end
    end
  end

  def email_csv(csv_string)
    period = DateTime.new(params[:date]['period(1i)'].to_i, params[:date]['period(2i)'].to_i).strftime('%B %Y')
    params_for_email = {
      to: params[:email],
      cc: '',
      subject: "Csv For #{params[:event_type]} #{params[:pod_info]}",
      content: "Hi #{params[:user_name]},<br>The attached csv contains data about subscription summary for period #{period}.",
      csvs: { "events #{period} #{params[:pod_info]}.csv" => csv_string }
    }
    CustomMailer.post(params_for_email).deliver_custom
  end

  def csv_columns
    [ 'name', 'full_domain', 'created_at', 'admin_name', 'admin_email',
      'amount/month', 'plan', 'renewal_period', 'total_agents', 'free_agents' ]
  end

  def account_details(event)
    event.account ? account_info(event.account) :
              deleted_account_info(DeletedCustomers.find_by(account_id: event.account_id), event.account_id)
  end

  def account_info(account)
    [ account.name, account.full_domain, account.created_at.strftime('%Y-%m-%d'),
      account.admin_first_name, account.admin_email ]
  end

  def deleted_account_info(account, account_id)
    return ["Account_id : #{account_id}", '', '', '', ''] if account.blank?

    [ account.full_domain.split(/\(|\)/).first, account.full_domain.split(/\(|\)/).last,
      account.account_info[:account_created_on].strftime('%Y-%m-%d'), account.admin_name,
      account.admin_email ]
  end

  def subscription_info(event)
    [ event.cmrr, plan_name(event), event.renewal_period, event.total_agents,
      event.free_agents ]
  end

  def plan_name(event)
    SubscriptionPlan.find(event.subscription_plan_id).name
  end
end
