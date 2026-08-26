# frozen_string_literal: true
module InfraConcerns
  module BigBrother
    extend ActiveSupport::Concern

    included do
      after_commit :_bb_record_stats, on: [:create, :update, :destroy]
    end

    private

    def _bb_record_stats
      return unless defined?(account_id)
      FsLogger.big_brother(_bb_msg)
    end

    def _bb_msg
      "s=#{_bb_shard},m=#{_bb_table},a=#{account_id},u=#{_bb_user_id},cu=#{_bb_current_user},id=#{id},uid=#{_bb_message_uuid},i=#{_bb_import?},t=#{_bb_type}#{_bb_extras}"
    end

    def _bb_shard
      ActiveRecord::Base.current_shard_selection.shard
    end

    def _bb_user_id
      User.current&.id
    end

    def _bb_current_user
      User.current&.id
    end

    def _bb_message_uuid
      Thread.current[:message_uuid]
    end

    def _bb_extras
      '' # no-op
    end

    def _bb_import?
      (EmailNotification.disabled?(account) || RequestStore.read(:partner_migration)) ? 1 : 0
    end

    def _bb_table
      self.class.to_s.gsub('::', '').tableize
    end

    def _bb_type
      if transaction_include_any_action?([:create])
        'c'
      elsif destroyed?
        'd'
      else
        'u'
      end
    end
  end
end
