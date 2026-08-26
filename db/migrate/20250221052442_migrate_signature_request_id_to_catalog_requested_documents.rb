class MigrateSignatureRequestIdToCatalogRequestedDocuments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: [:subscription]) do |account|
        begin
          account.make_current
          account.requested_catalog_items.includes(:signature_requests, :requested_documents).joins(:signature_requests).distinct.find_each do |requested_item|
            catalog_requested_document = requested_item.requested_documents.last
            catalog_requested_document.update(sign_request_id: requested_item.signature_requests.last.sign_request_id)
          end
        rescue => e
          puts "Failed MigrateSignatureRequestIdToCatalogRequestedDocuments account #{account.id} on shard #{shard}: #{e.message}\n#{e.backtrace.join("\n")}"
          Rails.logger.info("Failed MigrateSignatureRequestIdToCatalogRequestedDocuments account #{account.id} on shard #{shard}: #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: [:subcription]) do |account|
        begin
          account.make_current
          Catalog::RequestedDocument.update_all_in_batches( { signature_request_id: nil }, '`catalog_requested_documents`.`signature_request_id` IS NOT NULL')
        rescue => e
          puts "Failed MigrateSignatureRequestIdToCatalogRequestedDocuments account #{account.id} on shard #{shard}: #{e.message}\n#{e.backtrace.join("\n")}"
          Rails.logger.info("Failed MigrateSignatureRequestIdToCatalogRequestedDocuments account #{account.id} on shard #{shard}: #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end
    end
  end
end
