# frozen_string_literal: true
class AddPortalColumnsToWorkspaceViews < ActiveRecord::Migration[6.1]
  shard :none
  def up
    Sharding.run_on_all_shards do |shard_name|
      Rails.logger.info "Processing shard: #{shard_name}"
      AccountIterator.each(conditions: ['mode = ?', AccountConstants::ACCOUNT_MODES[:msp]]) do |account|
        begin
          Rails.logger.info "Processing account: #{account.id}"
          account.personalised_columns_views
                .where(filter_type_id: ApiWorkspaceConstants::FILTER_TYPE[:default_workspace_filter])
                .find_each do |view|
            data_set = view.data_set
            current_length = data_set['columns'].length
            # Skip if columns already exist, for restart handling
            next if data_set['columns'].key?('portal_name')
            # Add new portal columns
            data_set['columns'].merge!(
              portal_name: current_length + 1,
              portal_url: current_length + 2,
              email_domains: current_length + 3
            )
            # Update the view with new columns
            view.update(data_set: data_set)
            Rails.logger.info "Updated view #{view.id} for account #{account.id}"
          end
        rescue StandardError => e
          Rails.logger.error "Error updating view #{view.id} for account #{account.id}: #{e.message}"
          Rails.logger.error e.backtrace.join("\n")
        end
      end
    end
  end

  def down
    Sharding.run_on_all_shards do |shard_name|
      Rails.logger.info "Processing shard: #{shard_name}"
      AccountIterator.each(conditions: ['mode = 2']) do |account|
        Rails.logger.info "Processing account: #{account.id}"
        account.personalised_columns_views
              .where(filter_type_id: ApiWorkspaceConstants::FILTER_TYPE[:default_workspace_filter])
              .find_each do |view|
          data_set = view.data_set
          # Remove portal columns if they exist
          if data_set['columns'].key?('portal_name')
            data_set['columns'].delete('portal_name')
            data_set['columns'].delete('portal_url')
            data_set['columns'].delete('email_domains')
            # Reindex remaining columns to maintain sequential numbering
            reindexed_columns = {}
            sorted_columns = data_set['columns'].sort_by { |_, value| value }
            index = 0
            while index < sorted_columns.length
              column_name, _ = sorted_columns[index]
              reindexed_columns[column_name] = index + 1
              index += 1
            end
            data_set['columns'] = reindexed_columns
            view.update(data_set: data_set)
            Rails.logger.info "Reverted view #{view.id} for account #{account.id}"
          end
        end
      end
    end
  end
end
