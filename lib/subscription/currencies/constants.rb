module Subscription::Currencies::Constants
	
	BILLING_CURRENCIES = %w[AUD EUR GBP INR USD BRL ZAR]
	DEFAULT_CURRENCY = "USD"

  COUNTRY_MAPPING = 	{
		"INDIA" => "INR",
    "AUSTRALIA" => "AUD",
    "UNITED KINGDOM" => "GBP"
	}
	
  EUR_COUNTRIES = [ "AUSTRIA", "BELGIUM", "CYPRUS", "ESTONIA", "FINLAND", "FRANCE", "GERMANY", 
    "GREECE", "IRELAND", "ITALY", "LATVIA", "LUXEMBOURG", "MALTA", "NETHERLANDS", 
    "PORTUGAL", "SLOVAKIA", "SLOVENIA", "SPAIN", "ANDORRA", "KOSOVO", "MONTENEGRO", 
    "MONACO", "SAN MARINO", "THE VATICAN CITY" ]

  EUR_CURRENCY_MAPPING = Hash[ *EUR_COUNTRIES.collect { |country| [ country, "EUR" ] }.flatten ]
  COUNTRY_MAPPING.merge!(EUR_CURRENCY_MAPPING)

  CURRENCY_UNITS = { 
    "EUR" => "\u20AC", 
    "INR" => "\u20B9", 
    "USD" => "$",
    "GBP" => "\u00A3",
    "AUD" => "\u0024"
  }

  CURRENCY_ID_MAPPING = {
    'USD': 1,
    'EUR': 2,
    'INR': 3,
    'AUD': 4,
    'GBP': 5
  }.deep_freeze

  ID_CURRENCY_MAPPING = {
    1 => 'USD',
    2 => 'EUR',
    3 => 'INR',
    4 => 'AUD',
    5 => 'GBP'
  }.deep_freeze

  ADDON_NOT_FOUND_FOR_NEW_CURRENCY = 'ADDON_NOT_FOUND_FOR_NEW_CURRENCY'
  SWITCH_CURRENCY_SUCCESS_MESSAGE = 'Currency Migration Successful'

  SWITCH_CURRENCY_FAILD_MESSAGE = {
    ADDON_GROUP_ID_NOT_FOUND: 'Addon(s) group id not found in current currency',
    ADDON_NOT_FOUND_FOR_NEW_CURRENCY: 'Addon(s) not found in new currency',
  }
end
