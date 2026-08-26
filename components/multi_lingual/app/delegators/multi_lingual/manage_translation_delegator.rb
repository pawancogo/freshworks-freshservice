# frozen_string_literal: true
module MultiLingual
  class ManageTranslationDelegator < BaseDelegator
    attr_accessor :language

    validate :language_validation, if: -> { language.present? && @errors.blank? }

    def initialize(params)
      @current_account = Account.current
      @language = params[:language]
    end

    def language_validation
      return if @current_account.supported_languages.include?(language)
      @errors.add(:language, :invalid_language)
    end
  end
end
