# frozen_string_literal: true
class Solution::SupportedLanguageValidator < ActiveModel::Validator
  def validate(record)
    record.errors.add(:translations, I18n.t('solution.new_translation.language_not_supported')) if invalid_language_present?(record)
  end

  private

  def invalid_language_present?(record)
    ((record.translations&.keys || []) - Account.current.supported_languages).present?
  end
end
