# frozen_string_literal: true
class BackfillPageDimensionsForDocumentTemplates < ActiveRecord::Migration[6.1]
  shard :none

  BATCH_SIZE = 100
  SLEEP_BETWEEN_BATCHES = 0.1
  REDIS_EXPIRY = 259_200
  SCRIPT_KEY = 'backfill_page_dimensions_document_templates'
  STOP_KEY = "#{SCRIPT_KEY}:stop_key"
  PROCESSED_ACCOUNTS_KEY = "#{SCRIPT_KEY}:staging"

  def self.up
    total_processed = 0
    total_updated = 0
    total_skipped = 0
    total_errors = 0
    Current::MigrationQueue.enable_migration_queue! if defined?(Current::MigrationQueue)

    Sharding.run_on_all_shards do |shard|
      break if stop_requested?
      break if db_bottleneck?(shard)

      last_processed_id = BaseRedis.get_value_from_hash_key(PROCESSED_ACCOUNTS_KEY, shard).to_i
      Rails.logger.info("[BackfillPageDimensions] Starting migration on shard: #{shard} (resume from account_id > #{last_processed_id})")

      AccountIterator.each(joins: :subscription, conditions: ['accounts.id > ?', last_processed_id]) do |account|
        break if stop_requested?
        break if db_bottleneck?(shard)
        begin
          account.make_current
          stats = process_account_templates(account, shard)
          total_processed += stats[:processed]
          total_updated += stats[:updated]
          total_skipped += stats[:skipped]
          total_errors += stats[:errors]
          BaseRedis.add_to_hash_with_expiry(PROCESSED_ACCOUNTS_KEY, shard, account.id, REDIS_EXPIRY)
          Rails.logger.info("[BackfillPageDimensions] #{SCRIPT_KEY} completed for account #{account.id} on shard #{shard}: " \
                           "processed=#{stats[:processed]}, updated=#{stats[:updated]}, " \
                           "skipped=#{stats[:skipped]}, errors=#{stats[:errors]}")
        rescue => e
          total_errors += 1
          error_message = "Error processing account #{account.id} on shard #{shard}: #{e.message}"
          puts error_message
          Rails.logger.error("[BackfillPageDimensions] #{error_message}\n#{e.backtrace.join("\n")}")
        ensure
          Account.reset_current_account
        end
      end
      Rails.logger.info("[BackfillPageDimensions] Completed shard #{shard}")
    end

    Rails.logger.info("[BackfillPageDimensions] #{SCRIPT_KEY}: total processed=#{total_processed}, " \
                     "updated=#{total_updated}, skipped=#{total_skipped}, errors=#{total_errors}")
  end

  def self.down
    Rails.logger.info("[BackfillPageDimensions] Down migration - no action taken. " \
                     "Page dimensions data is retained as it's valid configuration.")
  end

  def self.stop_requested?
    BaseRedis.get_key(STOP_KEY).to_i == 1
  end

  def self.db_bottleneck?(shard)
    return false unless defined?(InfraAlertProcessor::ProcessRdsAlert)
    InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard)
  end

  private

  def self.process_account_templates(account, shard)
    stats = { processed: 0, updated: 0, skipped: 0, errors: 0 }
    templates_needing_update(account).find_each(batch_size: BATCH_SIZE) do |template|
      stats[:processed] += 1
      begin
        result = process_single_template(template)
        if result == :updated
          stats[:updated] += 1
        elsif result == :skipped
          stats[:skipped] += 1
        end
      rescue => e
        stats[:errors] += 1
        Rails.logger.error("[BackfillPageDimensions] Error processing template #{template.id} " \
                         "in account #{account.id} on shard #{shard}: #{e.message}")
      end

      sleep(SLEEP_BETWEEN_BATCHES) if (stats[:processed] % BATCH_SIZE).zero?
    end
    stats
  end

  def self.templates_needing_update(account)
    account.document_templates
           .unscoped
           .where(account_id: account.id)
           .joins(join_pdf_attachment_sql)
           .where(missing_page_dimensions_condition)
  end

  def self.join_pdf_attachment_sql
    <<-SQL.squish
      INNER JOIN itil_attachments ON itil_attachments.attachable_type = 'DocumentTemplate'
        AND itil_attachments.attachable_id = document_templates.id
        AND itil_attachments.attachment_data = 'pdf_attachment'
    SQL
  end

  def self.missing_page_dimensions_condition
    <<-SQL.squish
      (
        document_templates.configs IS NULL
        OR JSON_EXTRACT(document_templates.configs, '$.page_layout') IS NULL
        OR JSON_EXTRACT(document_templates.configs, '$.coordinate_system') IS NULL
        OR JSON_EXTRACT(document_templates.configs, '$.page_layout') = CAST('{}' AS JSON)
        OR JSON_EXTRACT(document_templates.configs, '$.coordinate_system') = CAST('{}' AS JSON)
      )
    SQL
  end

  def self.process_single_template(template)
    pdf_attachment = template.pdf_attachment
    if pdf_attachment.blank?
      Rails.logger.debug("[BackfillPageDimensions] Template #{template.id}: No pdf_attachment, skipping")
      return :skipped
    end
    if template.page_layout.present? && template.page_layout['total_pages'].present? &&
       template.coordinate_system.present? && template.coordinate_system.with_indifferent_access['origin'].present?
      Rails.logger.debug("[BackfillPageDimensions] Template #{template.id}: Already has valid page dimensions, skipping")
      return :skipped
    end
    page_layout_data = DocumentGenerator::Services::PdfPageDimensionExtractor.extract_from_attachment(pdf_attachment)
    if page_layout_data.blank?
      Rails.logger.warn("[BackfillPageDimensions] Template #{template.id}: Could not extract page dimensions from PDF")
      return :skipped
    end
    update_template_config(template, page_layout_data)
    :updated
  end

  def self.update_template_config(template, page_layout_data)
    current_configs = template.configs || {}
    updated_configs = current_configs.merge(
      'page_layout' => page_layout_data,
      'coordinate_system' => DocTemplate::Constants::DEFAULT_COORDINATE_SYSTEM
    )
    template.update_column(:configs, updated_configs)
    Rails.logger.info("[BackfillPageDimensions] Template #{template.id}: Updated with " \
                     "#{page_layout_data['total_pages']} pages")
  end
end
