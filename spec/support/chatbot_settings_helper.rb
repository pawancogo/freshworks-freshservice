module ChatbotSettingsHelper
  def create_chatbot_setting(account = @account)
    bot_setting_obj = account.build_chatbot_setting({})
    bot_setting_obj.rts_account_id = "DUMMYACCOUNTID"
    bot_setting_obj.rts_key = "DUMMYRTSKEY"
    bot_setting_obj.created_at = Time.zone.now
    bot_setting_obj.updated_at = Time.zone.now
    bot_setting_obj.save(validate: false)
    bot_setting_obj
  end
end
