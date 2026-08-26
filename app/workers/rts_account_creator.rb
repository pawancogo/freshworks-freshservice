# frozen_string_literal: true

class RtsAccountCreator < BaseWorker
  sidekiq_options queue: :fs_rts_consumer
  def perform(_args)
    save_rts
    iris_rts_mapping
  rescue StandardError => e
    message = "RTS Id: #{rts_account.id.to_s}, Message: #{e.message}"
    NewRelic::Agent.notice_error(e, { account_id: Account.current.id, message: message })
  end

  private

  def save_rts
    ::Rts::Client.new(
      rts_account_id: rts_account.id,
      rts_key: rts_account.key
    ).save_rts
  end

  def iris_rts_mapping
    IrisRtsMapping.new(rts_account_id: rts_account.id).identify_rts
  end

  def rts_account
    @_rts_account ||= begin
      rts_account = RtsAccount.new(host: ConvUiConfig['rts_api_url'],
                                    app_id: ConvUiConfig['rts_app_id'],
                                    app_secret: ConvUiConfig['rts_app_secret'])
      rts_account.register
      rts_account
    end
  end
end
