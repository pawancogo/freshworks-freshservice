module Sandbox::Helper::FreshidMigrationHelper
  #In case of sync Account.current id prod account, 
  #in case of sandbox account creation Account.current id sandbox account
  # Remove this method - FRESHID V1 DEPRECATE
  def freshid_v1_migration(args,sandbox_account=nil)
      # check freshid enabled for production
      # use source_account_id in case of account clone.
      prod_account_id = args[:source_account_id] || args[:prod_account_id]
      freshid_enabled = BaseRedis.get_key(Redis::RedisKeys.key(:freshid, prod_account_id)).try(:to_bool)
      #check freshid enabled for sandbox
      sandbox_freshid_enabled = BaseRedis.get_key(Redis::RedisKeys.key(:freshid,sandbox_account.id)).try(:to_bool) if sandbox_account.present?
      # Revert freshid if freshid is enabled  either for prod or sandbox 
      unless args[:sandbox_sync]
        Freshid::AgentsMigration.new.perform(revert_migration: true)  if sandbox_freshid_enabled || freshid_enabled
        sandbox_account.set_freshid_key(false) if sandbox_account.present?
      end
      #we need to enable freshid in sandox only if it is enabled in the prod account.
      Freshid::AgentsMigration.new.perform(args) if freshid_enabled
  end

  def freshid_v2_migration(args,options={})
    if Account.current.is_prod?
      return unless Account.current.freshid_org_v2_enabled?
    else
      if Thread.current[:cross_pod_clone]
        org_details = get_freshid_org_details_from_another_pod(args[:source_account_id], args[:source_region])
        options.merge!(org_details) if org_details
      else
        account_id = Thread.current[:account_clone] ? args[:source_account_id] : args[:prod_account_id]
        options.merge!(get_prod_details(account_id))
        return unless options[:freshid_v2_enabled] || Thread.current[:account_clone]
      end
    end
    Freshid::V2::UsersMigration.new.perform(args.merge(options))
  end

  def get_prod_details(account_id)
    prod_details = {}
    current_account = Account.current
    Sharding.select_shard_of(account_id) do
      prod_account = Account.fetch_by_id(account_id).make_current
      prod_details[:freshid_v2_enabled] = prod_account.freshid_org_v2_enabled?
      if prod_details[:freshid_v2_enabled]
        org_details = { org_domain: prod_account.organisation_domain }
        prod_details.merge!(org_details) if org_details
      end
    end
    current_account.make_current
    prod_details
  end

  def get_freshid_org_details_from_another_pod(account_id, source_region)
    request_params = {
      account_id: account_id
    }
    # Connect source region to collect org data
    resp = Fdadmin::ApiCalls.connect_regional_pod(request_params, source_region, :get, PodConfig['pod_paths']['freshid_org_endpoint'])
    resp[:org_details] ? resp[:org_details] : {}
  end

  def update_user_type_for_new_users(sandbox_freshid_account_id, sandbox_account_domain, new_user_ids)
    begin
      curr_account = Account.current
      batch_size = 200
      curr_account.contacts.where(id: new_user_ids).find_each(batch_size: batch_size) do |user|
        freshid_uuid = user.freshid_uuid
        Freshid::V2::Models::User.new({ id: freshid_uuid, uuid: freshid_uuid, domain: sandbox_account_domain}).destroy if user.user_already_mapped_in_org?
        Freshid::V2::Models::User.new(id: freshid_uuid).update({ employee: false }, curr_account.organisation_domain, true) if freshid_uuid.present?
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
  end
end