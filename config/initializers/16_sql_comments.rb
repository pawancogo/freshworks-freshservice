# frozen_string_literal: true

# Enable shard info on SQL queries
unless EnvHelper.ci? || ENV.fetch('RAILS_ASSET_BUILD', false)
  require 'active_record_shards/sql_comments'
  ActiveRecordShards::SqlComments.enable
end
