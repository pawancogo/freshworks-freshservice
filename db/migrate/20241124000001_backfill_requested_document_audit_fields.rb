# frozen_string_literal: true

class BackfillRequestedDocumentAuditFields < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: :subscription) do |account|
        begin
          account.make_current
          Rails.logger.info("Processing account #{account.id}")
          account.catalog_requested_documents.includes({ requested_item: :service_request }, :signature_requests).where(status: :completed).find_in_batches(batch_size: 100) do |batch|
          batch.each do |requested_document|
            begin
              ticket = requested_document.requested_item&.service_request              
              attributes = { generated_at: requested_document.note&.created_at || requested_document.updated_at }

              if ticket
                attributes.merge!(
                  owner_id: ticket.owner_id,
                  group_id: ticket.group_id,
                  workspace_id: ticket.workspace_id || Workspace.primary_workspace_display_id
                )
              end

              if requested_document.signature_meta.present?
                signed_at = requested_document.signature_requests.last&.meta_info&.dig('signed_at')
                attributes[:signed_at] = signed_at || requested_document.updated_at
              end

              # Use update_columns to skip callbacks and validations for backfill
              requested_document.update_columns(attributes)
            rescue StandardError => e
              Rails.logger.error("Failed to update requested_document #{requested_document.id}: #{e.message}")
              Rails.logger.error(e.backtrace.first(5).join("\n"))
              next
            end
          end
        rescue => e
          Rails.logger.error("Failed to process account #{account.id}: #{e.message}")
          Rails.logger.error(e.backtrace.first(5).join("\n"))
        end
      end
    end
    end
  end


  def self.down
    raise ActiveRecord::IrreversibleMigration, 'Cannot reverse migration'
  end
end

