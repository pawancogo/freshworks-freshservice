class AlterQuickbooksApplication < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard|
      begin
        qb_application = Integrations::Application.find_by(name: 'quickbooks')
        qb_application.options.delete(:after_destroy)
        qb_application.options.delete(:after_create)
        qb_application.save!
      rescue => e
        puts "Error while updating quickbooks application for #{shard}: #{e.message}\n#{e.backtrace.join("\n")}"
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      begin
        qb_application = Integrations::Application.find_by(name: 'quickbooks')
        qb_application.options[:after_destroy] = {
            :clazz => "Integrations::QuickbooksUtil",
            :method => "remove_app_from_qbo"
          }
        qb_application.options[:after_create] = {
            :clazz => "Integrations::QuickbooksUtil",
            :method => "add_remote_integrations_mapping"
          }
        qb_application.save!
      rescue => e
        puts "Error while updating quickbooks application for #{shard}: #{e.message}\n#{e.backtrace.join("\n")}"
      end
    end
  end
end
