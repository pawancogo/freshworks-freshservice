# frozen_string_literal: true
module MultiLingual
  class TranslationService
    class << self
      def should_translate?
        I18n.locale != Account.current.language.to_sym
      end
    end
  end
end
