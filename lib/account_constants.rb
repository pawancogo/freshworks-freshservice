# encoding: UTF-8
module AccountConstants

	ACCOUNT_MODES = { itsm: 1, msp: 2 }.with_indifferent_access.freeze

	ACCOUNT_STRATEGIES_VERSION = 'V0.1'

	DATEFORMATS = {
		1 => :non_us,
		2 => :us,
		3 => :japan
	}

	DATEFORMATS_TYPES = {
		us: {
		  short_day: { '12h' => "%b %-d %Y", '24h' => "%b %-d %Y" },
		  short_day_separated: { '12h' => "%b %-d, %Y", '24h' => "%b %-d, %Y" },
		  short_day_with_week: { '12h' => "%a, %b %-d, %Y", '24h' => "%a, %b %-d, %Y" },
		  short_day_with_month_and_time: { '12h' => "%a, %b %-d %l:%M %p", '24h' => "%a, %b %-d %k:%M" },
		  short_day_with_time: { '12h' => "%a, %b %-d, %Y %l:%M %p", '24h' => "%a, %b %-d, %Y %k:%M" },
		  short_day_with_time_and_zone: { '12h' => "%a, %b %-d, %Y %l:%M %p GMT %z", '24h' => "%a, %b %-d, %Y %k:%M GMT %z" },
		  short_account_date: { '12h' => "%m-%d-%Y", '24h' => "%m-%d-%Y" },
		  short_account_date_with_time: { '12h' => "%m-%d-%Y %l:%M %p", '24h' => "%m-%d-%Y %k:%M" },
		  short_day_with_time_separated: { '12h' => "%b %-d %Y, %l:%M %p", '24h' => "%b %-d %Y, %k:%M" },
		  short_day_with_long_time_separated: { '12h' => "%b %-d %Y, %l:%M:%S %p", '24h' => "%b %-d %Y, %k:%M:%S" },
		  short_date_with_year: { '12h' => "%b %-d, %Y %l:%M %p", '24h' => "%b %-d, %Y %k:%M" },
		  export_date_with_time: { '12h' => "%Y-%m-%d %k:%M", '24h' => "%Y-%m-%d %k:%M" }
		},
		non_us: {
		  short_day: { '12h' => "%-d %b %Y", '24h' => "%-d %b %Y" },
		  short_day_separated: { '12h' => "%-d %b, %Y", '24h' => "%-d %b, %Y" },
		  short_day_with_week: { '12h' => "%a, %-d %b, %Y", '24h' => "%a, %-d %b, %Y" },
		  short_day_with_month_and_time: { '12h' => "%a, %-d %b %l:%M %p", '24h' => "%a, %-d %b %k:%M" },
		  short_day_with_time: { '12h' => "%a, %-d %b, %Y %l:%M %p", '24h' => "%a, %-d %b, %Y %k:%M" },
		  short_day_with_time_and_zone: { '12h' => "%a, %-d %b, %Y %l:%M %p GMT %z", '24h' => "%a, %-d %b, %Y %k:%M GMT %z" },
		  short_account_date: { '12h' => "%d-%m-%Y", '24h' => "%d-%m-%Y" },
		  short_account_date_with_time: { '12h' => "%d-%m-%Y %l:%M %p", '24h' => "%d-%m-%Y %k:%M" },
		  short_day_with_time_separated: { '12h' => "%-d %b %Y, %l:%M %p", '24h' => "%-d %b %Y, %k:%M" },
		  short_day_with_long_time_separated: { '12h' => "%-d %b %Y, %l:%M:%S %p", '24h' => "%-d %b %Y, %k:%M:%S" },
		  short_date_with_year: { '12h' => "%-d %b, %Y %l:%M %p", '24h' => "%-d %b, %Y %k:%M" },
		  export_date_with_time: { '12h' => "%Y-%m-%d %k:%M", '24h' => "%Y-%m-%d %k:%M" }
		},
		japan: {
		  short_day: { '12h' => "%Y %b %-d", '24h' => "%Y %b %-d" },
		  short_day_separated: { '12h' => "%Y, %b %-d", '24h' => "%Y, %b %-d" },
		  short_day_with_week: { '12h' => "%a, %Y, %b %-d", '24h' => "%a, %Y, %b %-d" },
		  short_day_with_month_and_time: { '12h' => "%a, %b %-d %l:%M %p", '24h' => "%a, %b %-d %k:%M" },
		  short_day_with_time: { '12h' => "%a, %Y, %b %-d %l:%M %p", '24h' => "%a, %Y, %b %-d %k:%M" },
		  short_day_with_time_and_zone: { '12h' => "%a, %Y, %b %-d %l:%M %p GMT %z", '24h' => "%a, %Y, %b %-d %k:%M GMT %z" },
		  short_account_date: { '12h' => "%Y-%m-%d", '24h' => "%Y-%m-%d" },
		  short_account_date_with_time: { '12h' => "%Y-%m-%d %l:%M %p", '24h' => "%Y-%m-%d %k:%M" },
		  short_day_with_time_separated: { '12h' => "%Y %b %-d, %l:%M %p", '24h' => "%Y %b %-d, %k:%M" },
		  short_day_with_long_time_separated: { '12h' => "%Y %b %-d, %l:%M:%S %p", '24h' => "%Y %b %-d, %k:%M:%S" },
		  short_date_with_year: { '12h' => "%Y, %b %-d %l:%M %p", '24h' => "%Y, %b %-d %k:%M" },
		  export_date_with_time: { '12h' => "%Y-%m-%d %k:%M", '24h' => "%Y-%m-%d %k:%M" }
		}
	}

	system_date_format = { default_system_format: { '12h' => "%Y-%m-%d", '24h' => "%Y-%m-%d" } }
	
	DATEFORMATS_TYPES.keys.each do |key|
		DATEFORMATS_TYPES[key].merge!(system_date_format)
	end

	DATA_DATEFORMATS = { 
		:non_us	=> {
			:moment_date_with_week	=> 'ddd, D MMM, YYYY',
			:datepicker 			=> 'd M, yy', # exports
			:datepicker_escaped		=> 'd M yy',
			:datepicker_full_date	=> 'D, d M, yy',
			:datetime_placeholder	=> 'DD-MM-YYYY', # also used as moment format for JS date conversions
			:form_datepicker		=> 'dd-mm-yy', # form datepickers
			:filter_format			=> 'DD MMM, YYYY' # filters, account edit date
		},
	    :us => {
			:moment_date_with_week	=> 'ddd, MMM D, YYYY',
			:datepicker  			=> 'M d, yy',
			:datepicker_escaped		=> 'M d yy',
			:datepicker_full_date	=> 'D, M d, yy',
			:datetime_placeholder	=> 'MM-DD-YYYY',
			:form_datepicker		=> 'mm-dd-yy',
			:filter_format			=> 'MMM DD, YYYY'
		},
	    :japan => {
			:moment_date_with_week	=> 'ddd, YYYY, MMM D',
			:datepicker  			=> 'yy, M d',
			:datepicker_escaped		=> 'yy M d',
			:datepicker_full_date	=> 'D, yy, M d',
			:datetime_placeholder	=> 'YYYY-MM-DD',
			:form_datepicker		=> 'yy-mm-dd',
			:filter_format			=> 'YYYY, MMM DD'
		}
	}	

	CURRENCY = [
		["Australian Dollar (AUD)",       "AUD", "AUD"],
	  ["Baht (฿)",                    "฿", "THB"],
		["Canadian Dollar (CAD)",         "CAD", "CAD"],
		["Chinese Yuan Renminbi (CNY)", "CNY", "CNY"],
		["Danish Krone (DKK)",          "DKK", "DKK"],
		["Dirham (AED)",                "AED", "AED"],
		["Dollar ($)",                  "$", "USD"],
		["Egyptian Pound (EGP)",        "EGP", "EGP"],
		["Euro (€)",                    "€", "EUR"],
		["Forint (Ft)",                 "Ft", "HUF"],
		["Franc (CHF)",                 "CHF", "CHF"],
		["Hong Kong Dollar (HKD)",      "HKD", "HKD"],
		["Indonesia Rupiah (IDR)",      "IDR", "IDR"],
		["Israel Shekel (ILS)",         "ILS", "ILS"],
		["Koruna (Kč)",                 "Kč", "CZK"],
		["Krone (kr)",                  "kr", "ISK"],
		["Lira (₤)",                    "₤", "TRL"],
		["Malaysia Ringgit (MYR)",      "MYR", "MYR"],
		["Mexican Peso (MXN)",          "MXN", "MXN"],
		["Norwegian Krone (NOK)",       "NOK", "NOK"],
		["Omani Rial (OMR)",            "OMR", "OMR"],
		["Philippine Peso(PHP)",        "PHP", "PHP"],
		["Poland Zloty (PLN)",          "PLN", "PLN"],
		["Pound (£)",                   "£", "GBP"],
		["Pula (P)",                    "P",   "BWP"],
		["Qatari Riyal(QAR)",           "QAR", "QAR"],
		["Rand (R)",                    "R", "ZAR"],
		["Real (R$)",                   "R$", "BRL"],
		["Ruble (₽)",                   "₽", "RUB"],
		["Rupee (₹)",                   "₹", "INR"],
		["Saudi Arabian Riyal (SAR)",   "SAR", "SAR"],
		["Singapore Dollar (SGD)",      "SGD", "SGD"],
		["Swedish Krona(SEK)",          "SEK", "SEK"],
		["Taiwan Dollar (TWD)",         "TWD", "TWD"],
		["Vietnamese Dong (VND)",       "VND", "VND"],
		["Won (₩)",                     "₩", "KRW"],
		["Yen (¥)",                     "¥", "JPY"],
		["New Zealand Dollars (NZD)",		"NZD", "NZD"],
		["Jordanian Dinar (JOD)",		"JOD", "JOD"],
		["Bahrain Dinar (BD)",		      "BD", "BHD"]
	]

	CURRENCY_SYMBOLS = CURRENCY.map { |i| i.slice(0, 2) }

	CURRENCY_ISO = CURRENCY.each_with_object({}) { |i, h| h[i[1]] = i[2] }

	SUPPORTED_BANNER = 'freshid_banner_disabled'.freeze

	CURRENCY_LIST = CURRENCY_SYMBOLS.collect { |ind| ind[1] }
	
	DATEFORMATS_NAME_BY_VALUE = Hash[*DATEFORMATS.flatten]

	# EMAIL_REGEX = /(\b[-a-zA-Z0-9.'’&_%+]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,15}\b)/

  	# Default email settings for additional settings
  	DEFAULTS_FONT_SETTINGS = { 
    	:email_template => { 
	      "font-size"   => '14px',
	      "font-family" => '-apple-system,BlinkMacSystemFont,Segoe UI,Roboto,Helvetica Neue,Arial,sans-serif'
	    }
  	} 

  	# Used by API too...
    EMAIL_VALIDATOR = /\A(?:[-a-zA-Z0-9'’_&%=~+]+(?:\.[-a-zA-Z0-9'’_&%=~+]+)*)@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+\z/i
    EMAIL_REGEX = /(\b(?:[-a-zA-Z0-9'’_&%=~+]+(?:\.[-a-zA-Z0-9'’_&%=~+]+)*)@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+\b)/
    EMAIL_SCANNER = /\b(?:[-a-zA-Z0-9'’_&%=~+]+(?:\.[-a-zA-Z0-9'’_&%=~+]+)*)@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+\b/

    #Reason: EMAIL_SCANNER accepts email like "sample@domain.com;sample1@domain.com"
    #In case of bcc email should not accept so added new constant below.
    EMAIL_SCANNER_VALIDATOR = %r((\A(?:[-a-zA-Z0-9!#$%&'*+\/=?^_`{|}~]+(?:\.[-a-zA-Z0-9!#$%&'*+\/=?^_`{|}~]+)*)@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+\Z))m

    TEXT_HTML_MAPPING = {
    					  "&" => "&amp;",
	                      "<" => "&lt;",
	                      ">" => "&gt;", 
	                      "\t" => "&nbsp;&nbsp;&nbsp;&nbsp;",
	                      "\n" => "<br>", 
	                      "\"" => "&quot;",
	                      "\'" => "&#39;"
	                    }
	TEXT_HTML_MATCHER = Regexp.union(TEXT_HTML_MAPPING.keys)

	SPAM_EMAIL_EXACT_REGEX = /bank|paypal|finance|erection|free|apple|amazon/i
  	SPAM_EMAIL_APPRX_REGEX = /b[a]+[n]+[kc]+|p[auo]+[y]+[p]+[auo]+l|finance|erection|free|a[p]+le|[a]+[m]+[a]+[z]+[aoe]+n/i
  	SPECIAL_CHARACTERS_REGEX = /(?=.*([\x20-\x2F]|[\x3A-\x40]|[\x5B-\x60]|[\x7B-\x7E]))/
  	
  NAME_REGEX = /(\A(?=.*?[a-z])(?!.*--)[a-z\d]+[a-z\d-]*[a-z\d]+)\Z/

  MODE = {
    service_desk: 1,
    msp: 2
  }

	BOT_ALLOWED_PLANS_FOR_REQUESTER = [:estate, :estatefeb2018, :pro]

	ACCOUNT_SEGMENT_TYPES = {smb: 'SMB', non_smb: 'NON-SMB', default: 'DEFAULT'}.freeze # default denotes segment info not retrieved from Interstellar.
	SMB_ENRICHED_COMPANY_SIZE = [nil, 'No data', '', '1-10', '11-50', '51-250'].freeze
	NON_SMB_ENRICHED_SOURCE = ['MM TAM', 'Strategic MM TAM', 'Parent/child MM TAM', 'Parent/child CM TAM'].freeze

	# Freddy Copilot University URL
	FREDDY_COPILOT_UNIVERSITY_URL = 'https://www.freshworks.com/university/courses/freddy-ai-copilot-for-freshservice/'

  # Add new themes to this list when it's required.
  SUPPORTED_HOLIDAY_THEMES = [
    {
      id: 1,
      name: 'theme-1',	# theme-{id}
      display_name: 'winter_wonder', # will be translated in view (portal_preference.html.erb)
      img: 'themes/theme_1/thumbnail.svg',
      desc: 'winter_wonder_desc'
    },
    {
      id: 2,
      name: 'theme-2',
      display_name: 'break_free',
      img: 'themes/theme_2/thumbnail.svg',
      desc: 'break_free_desc'
    }
  ]

	# Add new themes to this list when it's required.
	DEW_SUPPORTED_HOLIDAY_THEMES = [
		{
		  id: 1,
		  name: 'theme-1',
		  display_name: 'winter_wonder',
		  img: 'themes/theme_1/dew_thumbnail.svg',
		  desc: 'winter_wonder_desc'
		},
		{
		  id: 2,
		  name: 'theme-2',
		  display_name: 'break_free',
		  img: 'themes/theme_2/dew_thumbnail.svg',
		  desc: 'break_free_desc'
		}
	]

  # DEW color palette options for branding customization
  SUPPORTED_DEW_COLORS = [
    { key: 'default', name: 'Default', hex: '#2362D9' },
    { key: 'tropical-mint', name: 'Tropical Mint', hex: '#11B981' },
    { key: 'crimson-pulse', name: 'Crimson Pulse', hex: '#E11D47' },
    { key: 'neon-orchid', name: 'Neon Orchid', hex: '#6731C4' },
    { key: 'golden-ember', name: 'Golden Ember', hex: '#D97707' }
  ]
	FRESHSERVICE_FOR_MSP_ACCOUNT_MODE = 'msp'.freeze
	ITSM_ACCOUNT_MODE = 'itsm'.freeze
	FRESHSERVICE_FOR_MSP_CLOUD_TYPE = 'msp'.freeze
	FRESHSERVICE_FOR_BUSINESS_TEAMS = 'esm'.freeze
	FRESHSERVICE_ITAM_VERSION = 'BASIC'.freeze
	DEVICE42_ITAM_VERSION = 'ADVANCED'.freeze

	# RBAC Configuration
	RBAC_PERMISSION_SCHEMA_PATH = Rails.root.join('config/advanced_rbac/permission_mapping.json').freeze

  def self.supported_themes
    SUPPORTED_HOLIDAY_THEMES.collect { |theme| theme[:id] }
  end

	def self.supported_currencies
		(Account.current&.vl_sep_hack_day?) ? CURRENCY_SYMBOLS : CURRENCY_SYMBOLS.reject { |x| x[1].eql?('P') }
	end

	def self.max_attachment_size_limit
		Account.current&.attachment_40mb_limit? ? 25 : 40
	end

	def self.max_attachment_size_bytes
		max_attachment_size_limit * 1024 * 1024
	end
end