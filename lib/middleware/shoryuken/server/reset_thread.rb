# frozen_string_literal: true

module Middleware
  module Shoryuken
    module Server
      class ResetThread
        def call(worker_instance, _queue, _sqs_msg, body)
          Account.reset_current
          Workspace.reset_current
          User.reset_current
          Portal.reset_current
          ActsAsTenant.current_tenant = nil

          I18n.locale = I18n.default_locale
          Thread.current[:time_zone] = nil
          Thread.current[:shard_selection] = nil
          Thread.current[:message_uuid] = nil
          Thread.current[:custom_labels] = nil
          Thread.current[:observer_doer_id] = nil
          Thread.current[:observer_type] = nil
          # resetting the email config upon job completion since worker set's it to send email via custom mailbox.
          ActionMailer::Base.unset_email_config
          RequestStore.clear!
          yield
        end
      end
    end
  end
end
