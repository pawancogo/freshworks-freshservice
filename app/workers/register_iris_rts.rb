# frozen_string_literal: true

class RegisterIrisRts < BaseWorker
  sidekiq_options queue: :fs_rts_consumer, retry: 3

  def perform(args)
    rts_account_id = Account.current.chatbot_setting.rts_account_id
    IrisRtsMapping.new(rts_account_id: rts_account_id).identify_rts
  end
end
