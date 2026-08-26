class ApiCurrenciesController < ApiApplicationController
  require 'eu_central_bank'
  include Pom::CurrencyFormatter
  before_action :load_currencies, only: [:index]
  before_action :validate_filter_params, only: [:index, :currency_formats]
  skip_before_action :load_object, only: [:currency_formats]

  def index
    @response_data = {currencies: currency_list}
    render '/response', status: 200
    end

  def currency_formats
    @response_data = {currency_formats: currency_formats_by_continent(params[:continent])}
    render '/response', status: 200
  end

  private

  def currency_list
    arr = []
    helpdesk_currency = AccountConstants::CURRENCY_ISO[current_account.currency_symbol] || current_account.currency_symbol
    AccountConstants.supported_currencies.each do |currency|
      iso_currency = AccountConstants::CURRENCY_ISO[currency[1]] || currency[1]
      begin
        conversion_rate = Money.new(Money::Currency.wrap(helpdesk_currency).subunit_to_unit, helpdesk_currency).exchange_to(iso_currency).fractional / Money::Currency.wrap(iso_currency).subunit_to_unit.to_f
      rescue
        conversion_rate = 1
      end
      arr.push( {
          id: iso_currency,
          symbol: currency[1],
          name: currency[0],
          conversion_rate: conversion_rate
      })
    end
    arr
  end

  def load_currencies
    @eu_bank = EuCentralBank.new
    MemoizeUntil.hour(:currency_conversion_rate) do
      @eu_bank.update_rates
      Money.default_bank = @eu_bank
    end
  end

  def validate_filter_params
    super(Pom::Constant::CURRENCY_FORMATS_PERMITTED_PARAMS)
  end
end
