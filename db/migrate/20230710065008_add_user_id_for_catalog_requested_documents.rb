class AddUserIdForCatalogRequestedDocuments < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          requested_documents = Catalog::RequestedDocument.includes(requested_item: { service_request: :itil_ticket }).where(user_id: nil, account_id: Account.current.id)
          requested_documents.find_each(batch_size: 300) do |requested_document|
            requested_document.update_column(:user_id, requested_document&.requested_item&.service_request&.itil_ticket&.requested_for)
          end
        rescue => e
          Rails.logger.info("Failed for account - #{Account.current.id}, message - #{e.message}")
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          requested_documents = Catalog::RequestedDocument.where(account_id: account.id)
          requested_documents.update_all_in_batches({ user_id: nil })
        rescue => e
          Rails.logger.info("Failed for account - #{Account.current.id}, message - #{e.message}")
        end
      end
    end
  end
end
