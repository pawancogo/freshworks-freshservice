class Language

  class << self
    def populate_available_locales
      available_locales_with_id = YAML.safe_load(ERB.new(File.read(Rails.root.join('config/languages.yml'))).result)
      available_locales_with_id.delete('alpha') if Rails.env.production?
      available_locales_with_id
    end
  end

  AVAILABLE_LOCALES_WITH_ID = populate_available_locales
  ALPHA_LANGUAGE = 'alpha'.freeze

	attr_accessor :code, :id, :name

	UNSUPPORTED = '-'
	CASE_INSENSITIVE_MAP = AVAILABLE_LOCALES_WITH_ID.keys.index_by { |code| code.downcase }.with_indifferent_access

	def initialize(args)
		args.each do |k,v|
			self.send("#{k.to_s}=",v)
		end
	end

	LANGUAGES = (AVAILABLE_LOCALES_WITH_ID.each.inject([]) do |arr, (code, lang)| 
					arr << self.new(:code => code, :id => lang.first, 
									:name => lang.last) 
					arr
				end)
	
	alias :to_s :name
	alias :to_i :id
	
	def to_sym
		code.to_sym
	end

	def to_key
		code.gsub('-','_').downcase
	end

	class << self

		def all
			LANGUAGES
		end

		def all_codes
			all.map(&:code)
		end

		def find(id)
			all.detect { |lang| lang.id == id.to_i}
		end

		def by_code(code)
			all.detect { |lang| lang.code == strip_bom(code) }
		end

		def by_name(name)
			all.detect { |lang| lang.name == name.to_s }
		end

		def current
			return nil unless Portal.current || Account.current
			by_code(current_language)
		end
		
		def for_current_account
			return nil if Account.current.blank?
			(by_code(Account.current.language) || default)
		end
		
		def default
			by_code("en")
		end

		def current_language(locale = I18n.locale.to_s)
			supported_languages.include?(locale) ? locale : current_portal.language
		end

		private

		def strip_bom(code)
			code.to_s.gsub("\xEF\xBB\xBF".force_encoding("UTF-8"), '')
		end

		def current_portal
			Portal.current || Account.current.main_portal_from_cache
		end

		def supported_languages
			[current_portal.language, *Account.current.supported_languages]
		end
	end
end