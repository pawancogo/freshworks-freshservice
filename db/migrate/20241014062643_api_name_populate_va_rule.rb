class ApiNamePopulateVaRule < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    Sharding.run_on_all_shards do
      VaRule.unscoped.where(api_name: nil).find_in_batches(batch_size: 100) do |batch|
        batch.each do |record|
          begin
            record.safe_send(:set_api_name)
            record.update_columns(api_name: record.api_name)
          rescue => e
            Rails.logger.info("[ApiName Update - up Failure]  [Exception] klass = #{record.class} | id = #{record.id} | message = #{e.message}")
            Rails.logger.info("[ApiName Update - up Failure]  [Exception] backtrace = #{e.backtrace}")
          end
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      VaRule.unscoped.find_in_batches(batch_size: 100) do |batch|
        batch.each do |record|
          begin
            record.update_columns(api_name: nil)
          rescue => e
            Rails.logger.info("[ApiName Update - down Failure]  [Exception] klass = #{record.class} | id = #{record.id} | message = #{e.message}")
            Rails.logger.info("[ApiName Update - down Failure]  [Exception] backtrace = #{e.backtrace}")
          end
        end
      end
    end
  end
end
