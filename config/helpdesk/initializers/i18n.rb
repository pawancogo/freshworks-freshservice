module I18n
  MODULE_NAME_PATTERN = /%{{([\w]*)}}/

  class << self
    def name_for_locale(locale)
      begin
        I18n.backend.translate(locale, "meta.language_name")
      rescue I18n::MissingTranslationData
        locale.to_s
      end
    end

    def available_locales
      Language::AVAILABLE_LOCALES_WITH_ID.keys.map(&:to_sym)
    end

    def available_locales_with_name
      @@available_locales_with_name ||= I18n.available_locales.each_with_object({}) {|(k, v), hash| 
        hash[I18n.name_for_locale(k)] = k
      }.sort_by {|p,q| p.to_s }.deep_freeze # to avoid any runtime manipulation
    end

    if !Rails.env.production?
      require Rails.root.join('lib/redis/test_language_redis')
      def translated_value(val)
        account_id = Thread.current[:account] && Thread.current[:account].id
        if (Redis::TestLanguageRedis.get_key(account_id).present? && val.is_a?(String))
          val = "#{val}$$$$"
        end
        val
      end

      def translate(...)
        val = super(...)
        translated_value(val)
      end

      def t(...)
        val = super(...)
        translated_value(val)
      end
    end

    # custom translation - upgrades will need to be checked.

    I18n.backend.instance_eval do
      def interpolate(locale, subject, values = {})
        return subject if I18n.module_translation?

        I18n.with_module do
          case subject
          when ::String then I18n.interpolate(subject, values)
          when ::Array then subject.map { |element| interpolate(locale, element, values) }
          else
            subject
          end
        end
      end

      # commented because `deep_interpolation` as an option is not passed in itildesk / related gems
      # might be required if we notice any future use-cases.

      # Deep interpolation
      #
      #   deep_interpolate { people: { ann: "Ann is %{ann}", john: "John is %{john}" } },
      #                    ann: 'good', john: 'big'
      #   #=> { people: { ann: "Ann is good", john: "John is big" } }
      # def deep_interpolate(locale, data, values = {})
      #   return data if values.empty?

      #   case data
      #   when ::String
      #     I18n.interpolate(data, values)
      #   when ::Hash
      #     data.each_with_object({}) do |(k, v), result|
      #       result[k] = deep_interpolate(locale, v, values)
      #     end
      #   when ::Array
      #     data.map do |v|
      #       deep_interpolate(locale, v, values)
      #     end
      #   else
      #     data
      #   end
      # end
    end

    INTERPOLATION_PATTERN = Regexp.union(INTERPOLATION_PATTERN, MODULE_NAME_PATTERN)

    # rubocop:disable Metrics/PerceivedComplexity
    def interpolate_hash(string, values)
      string.gsub(INTERPOLATION_PATTERN) do |match|
        if match == '%%'
          '%'
        else
          value = if $4 # is for custom translations
                    CustomTranslate.module_name($4)
                  else
                    key = ($1 || $2 || match.tr("%{}", "")).to_sym
                    # The `%{support_email}` placeholder within the translation string will be dynamically overridden here.
                    # Based on the account mode, the appropriate support email will be applied.
                    # Note: Do not pass the `support_email` value explicitly from the calling code.
                    values[:support_email] = Freshservice::Support.email if key.eql?(:support_email)
                    if values.key?(key)
                      values[key]
                    else
                      values.present? ? (config.missing_interpolation_argument_handler.call(key, values, string)) : match
                    end
                  end
          value = value.call(values) if value.respond_to?(:call)
          ($3) ? sprintf("%#{$3}", value) : value
        end
      end
    end
    # rubocop:enable Metrics/PerceivedComplexity

    def with_module
      Thread.current[:_i18n_module_translation] = true
      yield
    ensure
      Thread.current[:_i18n_module_translation] = nil
    end

    def module_translation?
      Thread.current[:_i18n_module_translation]
    end
    # end custom translation
  end
end

#I18n fallbacks if the it doesn't exists in a prticular language
I18n.backend.class.include(I18n::Backend::Fallbacks)

I18n.fallbacks.map('it' => 'en')
I18n.fallbacks.map('es' => 'en')
I18n.fallbacks.map('de' => 'en')
I18n.fallbacks.map('fr' => 'en')
I18n.fallbacks.map('nl' => 'en')
I18n.fallbacks.map('pl' => 'en')
I18n.fallbacks.map('pt-BR' => 'en')
I18n.fallbacks.map('pt-PT' => 'en')
I18n.fallbacks.map('fi' => 'en')
I18n.fallbacks.map('ru-RU' => 'en')
I18n.fallbacks.map('zh-CN' => 'en')
I18n.fallbacks.map('ja-JP' => 'en')
I18n.fallbacks.map('da' => 'en')
I18n.fallbacks.map('sl' => 'en')
I18n.fallbacks.map('es-LA' => 'en')
I18n.fallbacks.map('nb-NO' => 'en')
I18n.fallbacks.map('tr' => 'en')
I18n.fallbacks.map('sk' => 'en')
I18n.fallbacks.map('ca' => 'en')
I18n.fallbacks.map('id' => 'en')
I18n.fallbacks.map('vi' => 'en')
I18n.fallbacks.map('ko-KR' => 'en')
I18n.fallbacks.map('ko' => 'en')
I18n.fallbacks.map('hu' => 'en')
I18n.fallbacks.map('ar' => 'en')
I18n.fallbacks.map('et' => 'en')
I18n.fallbacks.map('th' => 'en')
I18n.fallbacks.map('cy-GB' => 'en')
I18n.fallbacks.map('he' => 'en')
I18n.fallbacks.map('zh-TW' => 'en')
I18n.fallbacks.map('ro' => 'en')
I18n.fallbacks.map('lv-LV' => 'en')
I18n.fallbacks.map('uk' => 'en')
I18n.fallbacks.map('sv-SE' => 'en')
I18n.fallbacks.map('cs' => 'en')
I18n.fallbacks.map('hr' => 'en')
I18n.fallbacks.map('fa' => 'en')
I18n.fallbacks.map('nep' => 'en')
I18n.fallbacks.map('ja' => 'en')
I18n.fallbacks.map('ru' => 'en')
I18n.fallbacks.map('bg' => 'en')
I18n.fallbacks.map('pt' => 'en')
I18n.fallbacks.map('sv' => 'en')
