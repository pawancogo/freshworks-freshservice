class AddSharedFieldFormToWorkspace < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(conditions: { mode: AccountConstants::ACCOUNT_MODES[:itsm] }, joins: :subscription) do |account|
        next unless account.service_catalog_enabled?
        begin
          account.workspaces.each do |workspace|
            next if workspace.global? || workspace.deleted? || workspace.service_catalog_reference_form.present?
            begin
              workspace.make_current
              service_catalog_reference_form = workspace.build_service_catalog_reference_form(name: "wrkspace_#{workspace.display_id}_service_catalog_reference_form", active: true)
              service_catalog_reference_form.save!
            rescue => e
              Rails.logger.error "Exception for account: #{account.id} workspace: #{workspace.id}, #{e.message}\n#{e.backtrace.join("\n")}"
            ensure
              Workspace.reset_current
            end
          end
        rescue => e
          Rails.logger.error "Exception for account: #{account.id} : #{e.message}\n#{e.backtrace.join("\n")}"
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(conditions: { mode: AccountConstants::ACCOUNT_MODES[:itsm] }, joins: :subscription) do |account|
        next unless account.service_catalog_enabled?
        begin
          account.workspaces.each do |workspace|
            next if workspace.global? || workspace.deleted? || workspace.service_catalog_reference_form.blank?
            begin
              workspace.make_current
              workspace.service_catalog_reference_form.destroy
            rescue => e
              Rails.logger.error "Exception for account: #{account.id} workspace: #{workspace.id}, #{e.message}\n#{e.backtrace.join("\n")}"
            ensure
              Workspace.reset_current
            end
          end
        rescue => e
          Rails.logger.error "Exception for account: #{account.id} : #{e.message}\n#{e.backtrace.join("\n")}"
        end
      end
    end
  end
end
