# frozen_string_literal: true
module ServiceObjects::User
  class RequesterDeactivation
    include Rails.application.routes.url_helpers

    attr_reader :account, :user

    def initialize(args)
      @account = Account.current
      @user = @account.all_users.find(args[:user_id])
      @client_ip = args[:client_ip]
    end

    def execute_requester_deactivation_process
      destroy_department_head_or_prime_user
      Users::ControllerMethods.deactivate_user_in_sandbox(account.sandbox_account_id, user.email) if account.has_sandbox?
      remove_requester_from_oncall
      # capture_audit_log(user, {deactivated: true})
    end

    private

    # def capture_audit_log(target_user, privacy_changes)
    #   Thread.current[:client_ip] = @client_ip
    #   user.send(:capture_audit_changes_for_privacy, privacy_changes)
    #   user.publish_audit_for_privacy(user.agent?, true)
    #   Thread.current[:client_ip] = nil
    # end

    def destroy_department_head_or_prime_user
      user_id = @user.id
      itil_departs = account.departments.where('head_id = ? or prime_user_id = ?', user_id, user_id)
      itil_departs.each do |depart|
        depart.head_id = nil if depart.head_id == user_id
        depart.prime_user_id = nil if depart.prime_user_id == user_id
        depart.save
      end
    end

    def remove_requester_from_oncall
      return unless @user.ocs_in_sync?

      Ocs::Worker::DeleteUser.enqueue({ product_user_id: @user.id })
    end
  end
end
