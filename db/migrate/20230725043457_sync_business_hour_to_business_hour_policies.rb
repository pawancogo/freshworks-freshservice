class SyncBusinessHourToBusinessHourPolicies < ActiveRecord::Migration[5.2]
  shard :all

  class << self

    def up
      @failed_accounts = Hash.new { |h, k| h[k] = [] }
      AccountIterator.each({ joins: :subscription, includes: :business_calendar }) do |account|
        account.business_calendar.each do |c|
          # syncing only non deleted business_calendar
          begin
            next if c.condition_data.blank? || c.business_calendar_policies.exists?
            c.business_calendar_policies.create!({
                                                   data: { conditions: c.condition_data },
                                                   module_type: :ticket,
                                                   name: "Ticket Policy for #{c.name}",
                                                   position: c.position,
                                                   workspace_id: c.workspace_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                                                 })
          rescue => e
            @failed_accounts[account.id] << [c.id, e.message]
          end
        end
      end
      Rails.logger.info "Failed accounts: #{@failed_accounts.inspect}"
    end

    def down
      @failed_accounts = Hash.new { |h, k| h[k] = [] }
      AccountIterator.each({ joins: :subscription, includes: :business_calendar_policies }) do |account|
        # not adding ticket scope as we're deleting all policies if we need to remove this.
        account.business_calendar_policies.each do |policy|
          begin
            policy.destroy!
          rescue => e
            @failed_accounts[account.id] << [policy.id, e.message]
          end
        end
      end
    end
  end
end
