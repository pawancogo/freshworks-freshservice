# frozen_string_literal: true

module ServiceBot::Helpers::TranslationsHelper
  def translations(i18n_keys, i18n_params = {})
    Hash[i18n_keys.map { |text| [text, I18n.t("answer_bot.templates.#{text}", **i18n_params)] }]
  end
end
