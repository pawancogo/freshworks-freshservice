module Helpdesk::Utils::LocaleMethods
  def set_locale
    I18n.locale = User.current&.language || Portal.current&.language || Account.current&.language || I18n.default_locale
  end

  def self.set_locale
    I18n.locale = User.current&.language || Portal.current&.language || Account.current&.language || I18n.default_locale
  end

  def set_user_locale(user)
    I18n.locale = user&.language || Portal.current&.language || Account.current&.language || I18n.default_locale
  end

  def api_set_locale
    if (Current.private_api? || Current.channel_api?) && request.headers.key?('Accept-Language')
      preferred_languages = request.headers['Accept-Language'].split(',')
      preferred_languages.each do |lang|
        code = lang.split(';')[0].strip
        lang_code = Language.by_code(code).try(:code) || RAILS_ISO_LOCALE_MAPPINGS.invert[code]
        if lang_code
          I18n.locale = lang_code
          Current.api_translate!
          break
        end
      end
    end
    I18n.locale = I18n.default_locale if !Current.api_translate?
  end

  RAILS_ISO_LOCALE_MAPPINGS = {
    'ja-JP' => 'ja',
    'lv-LV' => 'lv',
    'nb-NO' => 'no',
    'ru-RU' => 'ru',
    'es-LA' => 'es-419',
    'sv-SE' => 'sv',
    'cy-GB' => 'cy',
    'zh-CN' => 'zh'
  }.deep_freeze

  UNICODE_EMOJI_MAP = {
    "\\U0001F44B" => "👋",
    "\\U0001F4DC" => "📜",
    "\\U0001F62A" => "😪",
    "\\U0001F3AB" => "🎫",
    "\\U0001F642" => "🙂",
    "\\U0001F44D" => "👍",
    "\\U0001F4D6" => "📖",
    "\\U0001F4E6" => "📦",
    "\\U0001F4DD" => "📝",
    "\\U0001F4CB" => "📋",
    "\\U0001F579" => "🕹",
    "\\U0001F464" => "👤",
    "\\U0001F465" => "👥",
    "\\U0001F4B0" => "💰",
    "\\U0001F6A8" => "🚨",
    "\\U0001F46C" => "👬",
    "\\U0001F3EC" => "🏬",
    "\\U0001F538" => "🔸",
    "\\U0001F68F" => "🚏",
    "\\U0001F4CE" => "📎",
    "\\U0001F468‍\\U0001F527" => "👨‍🔧",
    "\\U0001F514" => "🔔",
    "\\U0001F39F️" => "🎟️",
    "\\U0001F504" => "🔄",
    "\\U0001F517" => "🔗",
    "\\U0001F6AB" => "🚫",
    "\\U0001F501" => "🔁",
    "\\U0001F38A" => "🎊"
  }.deep_freeze
end
