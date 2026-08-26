# frozen_string_literal: true

class MigrateDocumentAttachmentsToRequestedDocument < ActiveRecord::Migration[6.0]
  shard :none

  BATCH_SIZE = 1000

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          begin
            process_account_attachments(account)
            Rails.logger.info("Updated attachments for accountId #{account.id}")
          rescue => e
            Rails.logger.error("Failed to update attachments for accountId #{account.id}: #{e.message}")
          end
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          begin
            revert_account_attachments(account)
            Rails.logger.info("Reverted attachments for accountId #{account.id}")
          rescue => e
            Rails.logger.error("Failed to revert attachments for accountId #{account.id}: #{e.message}")
          end
        end
      end
    end
  end

  private

  def self.process_account_attachments(account)
    Catalog::RequestedDocument
      .where(account_id: account.id)
      .where.not(note_id: nil)
      .joins(:attachment)
      .includes(:attachment)
      .find_each(batch_size: BATCH_SIZE) do |document|
        next if document.attachment.nil?
        document.attachment.update_columns(attachable_type: 'Catalog::RequestedDocument', attachable_id: document.id)
      end
  end

  def self.revert_account_attachments(account)
    Catalog::RequestedDocument
      .where(account_id: account.id)
      .where.not(note_id: nil)
      .joins(:direct_attachment)
      .includes(:direct_attachment)
      .find_each(batch_size: BATCH_SIZE) do |document|
        next if document.direct_attachment.nil?
        document.direct_attachment.update_columns(attachable_type: 'Helpdesk::Note', attachable_id: document.note_id)
      end
  end
end

