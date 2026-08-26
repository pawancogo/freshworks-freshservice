class Import::ImportGoogleUsers < BaseWorker

  include  Helpdesk::ToggleEmailNotification
  
  sidekiq_options queue: :contact_import

  def perform(args)
    begin
      created = updated = 0 
      current_account = Account.current || Account.fetch_by_id(Account.current.id)
      current_user = current_account.users.find_by(email: args[:email])
      disable_user_activation(current_account)
      args[:params].each do |user|
        user_credentials = {
          :user => {
            :name => "#{user['name']}",
            :email => "#{user['email']}",
          }
        }
        ret_user = current_account.user_emails.user_for_email("#{user['email']}")
        unless ret_user.nil?
          user_credentials[:user][:deleted] = false
          updated += 1 if UserUpdateService.new({ user_params: user_credentials[:user].deep_stringify_keys, user_id: ret_user.id }).call
          ret_user.make_agent if (user['user_type'] && (user['user_type'].eql? "agent") && !ret_user.helpdesk_agent?)
        else
          user_new = UserCreateService.new({ user_params: user_credentials[:user] }).call
          created += 1 if user_new
          user_new.make_agent if (user['user_type'] && (user['user_type'].eql? "agent"))
        end
      end
    ensure
      enable_user_activation(current_account)
      current_account.requester_import && current_account.requester_import.destroy 
    end
    Itil::Notifier.send_with_sidekiq(:notify_requesters_import, current_user, {created: created, updated: updated})
  end
end