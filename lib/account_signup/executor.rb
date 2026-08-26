# frozen_string_literal: true
module AccountSignup
  class Executor
    include AccountSignup::SubscriptionHelper
    include AccountSignup::WorkspaceHelper
    include AccountSignup::ParamsHelper

    attr_reader :account, :subscription, :cloud_type_params

    def initialize(params: {})
      set_instance_variables(params)
    end

    def execute
      signup_begin_rescue do
        execute_subscription
        execute_workspace
      end
    end

    private

    def execute_workspace
      return unless cloud_type_params[:template_type_id]
      create_primary_ws
      assign_cloud_type_and_save unless subscription.cloud_type&.[]('template_type_id') # if template_type is already persisted, in execute_subscription no need to persist again.
    end

    def execute_subscription
      return if subscription.cloud_type&.[]('name')
      perform_subscription_actions
    end

    def signup_begin_rescue
      begin
        # If private_api is false, transaction is already handled in signup.save!
        Current.private_api? ? ActiveRecord::Base.transaction { yield } : yield
      rescue => e
        Rails.logger.tagged("SignupExecutorFailure-#{account.try(:id)}") { Rails.logger.error("Exception Occurred: #{e.message}\n #{e.backtrace.join("\n")}") }
        NewRelic::Agent.notice_error(e, { account_id: account.id, message: "Error occurred during signup, error_message: #{e.message}" })
        raise e
      end
    end

    def esm_cloud_type?
      cloud_type_params[:name]&.upcase == Subscription::CLOUD_TYPES[:esm]
    end

    def set_instance_variables(params)
      Rails.logger.info("AccountSignup::Executor params: #{params.inspect}")
      @skipped = params[:skip]
      @cloud_type_params = process_cloud_type_params(params[:cloud_type], params[:signup_mode])
      @ma_msp = params[:ma_msp]
      @account = Account.current
      @subscription = @account.subscription
    end
  end
end
