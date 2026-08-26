# frozen_string_literal: true
module Itil::PicklistDisplayid
  extend ActiveSupport::Concern
  include RedisDisplayId::Enabler
  BEGIN_CHOICE_ID = 0
  included do
    enable_redis_display_id key_proc: Proc.new { "#{$redis_namespace}:#{Redis::RedisKeys.key( :"#{name.parameterize.underscore}_display_id", Account.current.new_choice_display_id_logic? ? (Account.current.is_sandbox? ? Account.current.prod_account_id : Account.current.id) : Account.current.id )}" }
  end
  def get_max_display_id(column)
    if Account.current.new_choice_display_id_logic?
        return get_max_display_id_from_db(Account.current.id) + 1 if !Account.current.has_sandbox? && !Account.current.is_sandbox?
        acc_id_hash = get_account_ids
        pd_max_display_id = perform_in_shard(acc_id_hash[:pd_acc_id])
        sb_max_display_id = perform_in_shard(acc_id_hash[:sb_acc_id])
        [pd_max_display_id, sb_max_display_id].max + 1
    else
      get_max_display_id_from_db(account_id) + 1
    end
  end

  def get_account_ids
    Account.current.is_sandbox? ? {pd_acc_id: Account.current.prod_account_id, sb_acc_id: Account.current.id} : {pd_acc_id: Account.current.id, sb_acc_id: Account.current.sandbox_account_id}
  end

  def perform_in_shard(acc_id)
    acc = Account.current
    max_display_id = nil
    begin
      Sharding.select_shard_of(acc_id) do
        Account.fetch_by_id(acc_id).make_current
        ActsAsTenant.current_tenant = Account.current
        max_display_id = get_max_display_id_from_db(acc_id)
      end
    ensure
      acc.make_current
      ActsAsTenant.current_tenant = Account.current
    end
    return max_display_id
  end

  def get_max_display_id_from_db(acc_id)
    self.class.where(account_id: acc_id).maximum(:display_id) || BEGIN_CHOICE_ID
  end

  private

  def strip_value
    value.strip! if value.present?
  end
end
