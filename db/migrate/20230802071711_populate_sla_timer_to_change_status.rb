# frozen_string_literal: true
class PopulateSlaTimerToChangeStatus < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    AccountIterator.each({ joins: :subscription }) do |account|
      Itil::Status.get_status_from_cache(account, :change).each do |status|
        next unless status.is_default
        status.diff_allowed = false # not to sync in sandbox since we'll sync the same in sandbox as well.
        raise "Failed #{status.id}" unless status.update_attribute(:sla_timer, Itil::ChangeConstants::DEFAULT_SLA_TIMER[status.status_id]) # CALLBACKS ARE TRIGGERED HERE BUT NOT VALIDATIONS.
      end
    end
  end

  def self.down
    AccountIterator.each({ joins: :subscription }) do |account|
      Itil::Status.get_status_from_cache(account, :change).each do |status|
        next unless status.is_default
        status.diff_allowed = false
        raise "Failed #{status.id}" unless status.update_attribute(:sla_timer, Itil::Status::SLA_TIMER[:on])
      end
    end
  end
end
