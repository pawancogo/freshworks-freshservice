# frozen_string_literal: true
module Billing::ServiceObjects
  class Role
    attr_reader :params, :freshid_user_id

    def initialize(params)
      @params = params
      @freshid_user_id = params[:freshid_user_id]
    end

    def access?
      @freshid_account_ids = JSON.parse(params[:fid_account_ids]).split(',').collect(&:strip)
      @response_array = fetch_response
    end

    private

    def fetch_response
      @response_array = []
      group_accounts_by_shard.each do |shard_name, shard_objs|
        Sharding.run_on_shard(shard_name) do
          Sharding.run_on_replica do
            shard_objs.each do |shard_obj|
              begin
                org_account_access?(shard_obj.account_id)
              rescue => e
                Rails.logger.tagged('UBX-VALIDATION-CONTROLLER') { Rails.logger.error("Error when fetching response for account id: #{shard_obj.account_id} Error: #{e}\nMessage: #{e&.message}\nBacktrace:\n#{e&.backtrace&.join("\n")}") }
              ensure
                Account.reset_current_account
              end
            end
          end
        end
      end
      @response_array
    end

    def org_account_access?(account_id)
      current_account = Account.fetch_by_id(account_id).make_current
      @response_array << { fid_account_id: @fs_account_id_freshid_account_id_hash[account_id], has_access: check_user_access(current_account) }
    end

    def check_user_access(current_account)
      freshid_user = get_freshid_user(current_account)
      freshid_user.present? && current_account.subscription_from_cache.ubx_subscription_id.present? && check_billing_admin_privilege(freshid_user)
    end

    def get_freshid_user(current_account)
      current_account.users.find_by(freshid_user_id: freshid_user_id)
    end

    def check_billing_admin_privilege(freshid_user)
      freshid_user.privilege?(:manage_account)
    end

    def group_accounts_by_shard
      ShardMapping.where(account_id: retrieve_fs_account_ids).group_by { |shard| shard.shard_name }
    end

    def retrieve_fs_account_ids
      fs_account_id_freshid_account_id_hash.keys
    end

    def fs_account_id_freshid_account_id_hash
      @fs_account_id_freshid_account_id_hash ||= Hash[OrgAccount.where(freshid_account_id: @freshid_account_ids).pluck(:account_id, :freshid_account_id)]
    end
  end
end
