# frozen_string_literal: true

if Rails.version > '7'
  require 'active_record_shards/sql_comments'
  # rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming
  module ActiveRecordShardsPatch
    def execute(query, name = nil, async: false)
      shard = ActiveRecord::Base.current_shard_selection.shard
      shard_text = shard ? "shard #{shard}" : 'unsharded'
      replica = ActiveRecord::Base.current_shard_selection.on_replica?
      replica_text = replica ? 'replica' : 'primary'
      query = "/* #{shard_text} #{replica_text} */ " + query
      super(query, name)
    end
  end
  ActiveRecordShards::SqlComments::Methods.prepend ActiveRecordShardsPatch

  # https://github.com/rails/rails/issues/48617#issuecomment-2205940350
  # When upgrading from Rails 6.1 to 7.0, cached ActiveRecord objects created
  # under Rails 6.1 may be missing the @strict_loading_mode instance variable
  # introduced in Rails 7.
  #
  # If these stale cached records are loaded after the upgrade, the
  # strict_loading_mode reader can return nil. Downstream code then attempts
  # to call `strict_loading!` with an invalid `mode:` value, resulting in:
  #
  #   ArgumentError: The :mode option must be one of [:all, :n_plus_one_only]
  #
  # This occurs even if the application does not explicitly use strict loading.
  # We can remove the following patch code after we move to rails 7.1

  module ActiveRecordBaseMonkeyPatch
    def strict_loading_mode
      @strict_loading_mode || :all
    end
  end

  ActiveSupport.on_load(:active_record) { prepend ActiveRecordBaseMonkeyPatch }
  
  # Typhoeus Faraday adapter: override configure_proxy to set proxy URL and proxyuserpwd but NOT
  # req.options[:proxyauth] = :any. Some proxies reject or misbehave when proxyauth is set;
  # libcurl still uses proxyuserpwd when present.
  module Faraday
    class Adapter
      class Typhoeus
        private

        def configure_proxy(req, env)
          proxy = env[:request][:proxy]
          return unless proxy

          req.options[:proxy] = "#{proxy[:uri].scheme}://#{proxy[:uri].host}:#{proxy[:uri].port}"
          return unless proxy[:user] && proxy[:password]

          req.options[:proxyuserpwd] = "#{proxy[:user]}:#{proxy[:password]}"
        end
      end
    end
  end
  # rubocop:enable Cop/CopDisableFinder, Zeitwerk/Naming
end
