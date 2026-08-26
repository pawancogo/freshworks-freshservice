# frozen_string_literal: true
module Pom::CurrencyFormatter
  include Pom::Constant
  include ActionView::Helpers::NumberHelper

  def currency_formats_by_continent(continent = nil)
    continent.nil? ? CURRENCY_FORMATS : CURRENCY_FORMATS.select { |row| row[:continent_code].casecmp?(continent) }
  end

  def valid_country?(currency_country)
    COUNTRY_CURRENCY_HASH.key?(currency_country.downcase) if currency_country.present?
  end

  def currency_separator_for_country(country)
    valid_country?(country) ? COUNTRY_CURRENCY_HASH[country.downcase] : DEFAULT_DECIMAL_SEPARATOR
  end

  def format_currency_with_country(amount, country)
    number_to_currency(amount, separator: currency_separator_for_country(country), format: '%n', precision: 2, delimiter:'')
  end
end
