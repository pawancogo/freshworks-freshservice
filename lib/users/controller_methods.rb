module Users::ControllerMethods
  # finding user based on email instead of PK in sandbox, as user could be created in both sb/prod after sandbox creation
  def self.remove_in_sandbox(sandbox_account_id, user_email)
    prod_account = Account.current
    begin
      Sharding.select_sandbox_shard do
        account = Account.fetch_by_id(sandbox_account_id).make_current
        user = account.all_users.find_by(email: user_email)
        if user.present?
          if user.agent
            user.make_customer(via_forgot: true)
            opt = { agent: true }
          end
          user.forget(opt)
        end
        Account.reset_current
      end
    rescue Exception => e
      Rails.logger.error "Error while fetching sandbox account-> \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      false
    ensure
      prod_account.make_current
    end
  end

  # if an user deactivated in main account then also deactivating in sandbox account to sync it.
  def self.deactivate_user_in_sandbox(sandbox_account_id, user_email)
    prod_account = Account.current
    begin
      Sharding.select_sandbox_shard do
        account = Account.fetch_by_id(sandbox_account_id).make_current
        user = account.users.find_by(email: user_email)
        user.agent? ? user.deactivate_agent! : user.deactivate_contact! if user.present?
        Account.reset_current
      end
    rescue Exception => e
      Rails.logger.error "Error while fetching sandbox account-> \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      false
    ensure
      prod_account.make_current
    end
  end

  # if an user reactivated in main account then also reactivating in sandbox account to sync it.
  def self.reactivate_user_in_sandbox(sandbox_account_id, user_email)
    prod_account = Account.current
    begin
      Sharding.select_sandbox_shard do
        account = Account.fetch_by_id(sandbox_account_id).make_current
        user = account.all_users.find_by(email: user_email)
        user.agent? ? user.reactivate_agent! : user.reactivate_contact! if user.present?
        Account.reset_current
      end
    rescue Exception => e
      Rails.logger.error "Error while fetching sandbox account-> \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      false
    ensure
      prod_account.make_current
    end
  end
end
