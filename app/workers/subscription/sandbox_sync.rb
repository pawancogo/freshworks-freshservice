# frozen_string_literal: true

class Subscription::SandboxSync < BaseWorker
  sidekiq_options queue: :legacy_sandbox

  INSERT = [:purchase_order]
  SKIP = Sandbox::Constants::FEATURES_TO_SKIP.dup.map! { |x| x.tableize.tableize[0..-10].to_sym }.freeze

  def perform(args)
    @account = Account.current
    @sandbox_account_id = @account.sandbox_account_id
    return unless @sandbox_account_id
    args.symbolize_keys!
    sync_features(args)
  end

  # rubocop:disable Metrics/AbcSize
  def sync_features(args)
    begin
      Sharding.select_sandbox_shard do
        account = Account.fetch_by_id(@sandbox_account_id).make_current

        features_to_add = (args[:features_to_add].map!(&:to_sym) - INSERT - SKIP - account.feature_list_from_cache)
        account.add_features(features_to_add) if features_to_add.present?

        if args[:features_to_add].include?(INSERT.first) && !account.feature_from_cache.key?(INSERT.first)
          new_feature = account.features.send(INSERT.first)
          new_feature.update_columns(created_at: Time.now.utc, updated_at: Time.now.utc)
          account.clear_account_features_cache
        end
      end
    rescue => e
      Rails.logger.info "Sandbox feature sync failed for Account:#{@account.id} and SandBox:#{@sandbox_account_id}"
      Rails.logger.error("#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join('\n')}")
    ensure
      @account.make_current
    end
  end
  # rubocop:enable Metrics/AbcSize
end
