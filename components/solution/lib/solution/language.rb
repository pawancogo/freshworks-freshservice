# frozen_string_literal: true

module Solution
  module Language
    extend self

    # TODO: Make this method more readable
    # If no locale is given, current_language will override the account primary language to nil
    # If the provided locale is the account primary language, current_language will return nil
    # If the account's secondary languages contain the provided locale, current_language will return the locale as it is
    # If the provided locale is not a part of account's supported languages, current_language will return nil
    def current_language(locale = nil)
      return nil unless Account.current.kbase_multilingual_enabled?
      language = ::Language.by_code(language_code(locale))
      language.code unless language == ::Language.for_current_account
    end

    def language_code(locale)
      locale = Thread.current[:solution_language] || locale
      locale ? ::Language.current_language(locale) : ::Language.current_language
    end

    def set_solution_language(locale)
      Thread.current[:solution_language] = locale || current_portal.language
    end

    # When kbase_multilingual is disabled, by default language:null will be passed to freshquery to render only primary articles
    def freshquery(locale = Account.current.language, support_portal = false)
      locale = Account.current.language unless Account.current.kbase_multilingual_enabled?
      language = ::Language.by_code(::Language.current_language(locale))
      Search::Utils.build_freshquery(language_query(language, support_portal))
    end

    private

    def language_query(language, support_portal)
      { language: [] }.tap do |freshquery|
        if language == ::Language.for_current_account
          freshquery[:language] << 'null'
        else
          freshquery[:language] << "'#{language.code}'"
          freshquery[:language] << 'null' if support_portal
        end
      end
    end

    def current_portal
      Portal.current || Account.current.main_portal_from_cache
    end
  end
end
