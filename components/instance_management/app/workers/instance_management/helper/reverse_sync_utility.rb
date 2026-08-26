# frozen_string_literal: true
# frozen_string_literal: true
module InstanceManagement
  module Helper
    class ReverseSyncUtility
      attr_accessor :model_class_name, :operation, :entity_api_name, :current_user_email, :entity_hash

      def initialize(args, options: {})
        self.operation = args[:operation]
        self.model_class_name = args[:model_name]
        self.entity_api_name = args[:entity_api_name]
        self.current_user_email = args[:current_user_email]
        self.entity_hash = args[:entity_hash]
      end

      def perform
        cloned_account_list = Account.current.cloned_instances.other_active_instances.pluck(:cloned_account_id)
        Rails.logger.info('im cloned accounts not found') and return if cloned_account_list.blank?
        Rails.logger.info("cloned_account_list: #{cloned_account_list.inspect}")
        cloned_account_list.each do |account_id|
          begin
            InstanceManagement::Helper::SwitchAccount.switch_account_and_run(account_id) do
              user = Account.current.users.find_by(email: current_user_email) if current_user_email.present?
              user = user || Account.current.system_user_from_cache
              user.make_current
              model_class = model_class_name.present? ? ActiveRecord::Base.const_get(model_class_name).new : Account.current
              model_class.safe_send(:im_reverse_sync, operation, entity_api_name, entity_hash)
            end
          rescue => e
            Rails.logger.info("Exception occurred in im_reverse_sync for account id - #{account_id} - Message : #{e.message} Backtrace : #{e.backtrace.join("\n")}")
            NewRelic::Agent.notice_error(e, { custom_params: { description: "Exception occurred in im_reverse_sync for account id - #{account_id}" } })
            next
          end
        end
      end
    end
  end
end
