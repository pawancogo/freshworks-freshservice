# frozen_string_literal: true

class SyncDefaultFormForDocumentTemplates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          count = execute_migration_code(account)
          Rails.logger.info("SyncDefaultFormForDocumentTemplates: migrated #{count} templates for account #{account.id}")
        rescue => e
          Rails.logger.error("SyncDefaultFormForDocumentTemplates: failed for account #{account.id}: #{e.message}")
        end
      end
    end
  end

  def self.down
    # irreversible
  end

  private

  def self.execute_migration_code(account)
    count = 0

    account.document_templates.includes(:form).find_each(batch_size: 100) do |template|
      next if template.form.present?

      begin
        DocumentGenerator::FormHelper.sync_default_form(template)
        count += 1
      rescue => e
        str = "form migration failed for template #{template.id}: #{e.message}\n#{e.backtrace.join('\n')}"
        Rails.logger.error(str)
        puts str
      end
    end

    count
  end
end
