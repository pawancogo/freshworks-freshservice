# frozen_string_literal: true

class PopulateDocumentIdInNotesMetaInfo < ActiveRecord::Migration[6.0]
  shard :none

  NOTES_BATCH_SIZE = 1000

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          begin
            process_account_notes(account)
            Rails.logger.info("Updated meta_info for accountId #{account.id}")
          rescue => e
            Rails.logger.error("Failed to update meta_info for accountId #{account.id}: #{e.message}")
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
            revert_account_notes(account)
            Rails.logger.info("Reverted meta_info for accountId #{account.id}")
          rescue => e
            Rails.logger.error("Failed to revert meta_info for accountId #{account.id}: #{e.message}")
          end
        end
      end
    end
  end

  private

  def self.process_account_notes(account)
    Catalog::RequestedDocument
      .where(account_id: account.id)
      .where.not(note_id: nil)
      .find_each(batch_size: NOTES_BATCH_SIZE) do |document|
        note = Helpdesk::Note.find_by(id: document.note_id, account_id: account.id)
        next unless note.present?
        next if note.requested_document_id.present?
        note.update_column(:meta_info, (note.meta_info || {}).merge('requested_document_id' => document.id))
      end
  end

  def self.revert_account_notes(account)
    Helpdesk::Note
      .where(account_id: account.id)
      .where("meta_info IS NOT NULL AND JSON_EXTRACT(meta_info, '$.requested_document_id') IS NOT NULL")
      .find_each(batch_size: NOTES_BATCH_SIZE) do |note|
        meta_info = (note.meta_info || {}).except('requested_document_id')
        note.update_column(:meta_info, meta_info.empty? ? nil : meta_info)
      end
  end
end

