class AddDefaultValueToContactFieldDataTextBlob < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |_shard|
      AccountIterator.each do |account|
        begin
          account.make_current
          ContactFieldData.where(cf_text_blob: nil).in_batches(of: 1000) do |batch|
            batch.update_all(cf_text_blob: {}) # Efficient DB-level update
          end
        rescue => e
          Rails.logger.info("Failed AddDefaultValueToContactFieldDataTextBlob #{account.id} - with exception #{e.message} backtrace #{e.backtrace.join("\n")}")
        end
      end
    end
  end

  def self.down
    raise ActiveRecord::IrreversibleMigration, "Cannot revert cf_text_blob update to {}"
  end

end
