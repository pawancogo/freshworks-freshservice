class PopulateSlaTimerToProblemStatus < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    AccountIterator.each({ joins: :subscription }) do |account|
      account.problem_statuses.where(is_default: true).each do |status|
        status.diff_allowed = false
        raise "Failed #{status.id}" unless status.update_attribute(:sla_timer, Itil::ProblemConstants::DEFAULT_SLA_TIMER[status.status_id])
      end
    end
  end

  def self.down
    AccountIterator.each({ joins: :subscription }) do |account|
      account.problem_statuses.where(is_default: true).each do |status|
        status.diff_allowed = false
        raise "Failed #{status.id}" unless status.update_attribute(:sla_timer, 'on')
      end
    end
  end
end
