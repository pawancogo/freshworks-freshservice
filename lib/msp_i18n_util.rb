# frozen_string_literal: true
class MspI18nUtil
  MSP_I18N_KEY_MAP = {
    'module_names.requesters' => 'module_names.contacts',
    'module_names.Requesters' => 'module_names.Contacts',
    'module_names.requester' => 'module_names.contact',
    'module_names.Requester' => 'module_names.Contact'
  }

  def self.i18n(key, *args)
    altered_key = (Account.current&.msp_enabled? && MSP_I18N_KEY_MAP[key]) ? MSP_I18N_KEY_MAP[key] : key

    I18n.t(altered_key, *args)
  end
end
