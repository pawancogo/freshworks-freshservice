# frozen_string_literal: true

require "#{Rails.root}/spec/support/sla_helper.rb"
module SlaPoliciesSandboxHelper
  include SlaHelper
  ACTIONS = [:deleted, :modified, :added]

  def slapolicy_data
    sla_policy_data = {"helpdesk/sla_policy": {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_slapolicy_data")
      if data.empty?
        sla_policy_data["helpdesk/sla_policy".to_sym].delete(action)
      else
        sla_policy_data["helpdesk/sla_policy".to_sym][action] = data
      end
    end
    sla_policy_data
  end

  def added_slapolicy_data
    added_sla_data = {}
    3.times do
     sla =  sla_policy_in_hours(3, {account_id: Account.current.id})
     added_sla_data.merge!({"#{sla.id}.txt": Hash[sla.attributes.except("account_id", "created_at", "updated_at")]})
    end
    added_sla_data
  end

  def modified_slapolicy_data
    sla_policy = Account.current.sla_policies.where(is_default: false).last
    return {} unless sla_policy
    old_value = sla_policy.name
    sla_policy.update({name: "test_update_sla_policy_1"})
    sla_policy.save(validate: false)
    sla_policy.save(validate: false) ? {"#{sla_policy.id}.txt": {name: [old_value , sla_policy.name]}} : {}
  end

  def deleted_slapolicy_data
    sla_policy = Account.current.sla_policies.where(is_default: false).last
    return {} unless sla_policy
    deleted_data = {"#{sla_policy.id}.txt": Hash[sla_policy.attributes.except("account_id", "created_at", "updated_at")]}
    sla_policy.destroy ? deleted_data : {}
  end
end
