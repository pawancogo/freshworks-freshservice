# frozen_string_literal: true
class Billing::Service::AddonService
  class << self
    def invoices_charge_addon(quantity, addon_id)
      begin
        url = Ubx::Constants::ENDPOINTS[:invoices_charge_addon]
        ubx_wrapper = Billing::UbxWrapper.new(addon_payload(quantity, addon_id), url, :post)
        ubx_wrapper.perform
      rescue => e
        error_message = "Exception occurred in invoices_charge_addon::#{current_account.id}\n#{e.message}"
        error_message += "\n#{e.http_body}" if e.is_a? RestClient::ExceptionWithResponse
        Rails.logger.error(error_message)
        raise e
      end
    end

    def addon_amount(addon_id)
      begin
        response = retrieve_addons(construct_addon_params('is', [addon_id]))
        return false unless response
        addon_list = response['list']
        addon_list.first.dig('addon', 'price')
      rescue => e
        error_message = "Exception occurred in addon_amount::#{current_account.id}\n#{e.message}"
        error_message += "\n#{e.http_body}" if e.is_a? RestClient::ExceptionWithResponse
        Rails.logger.info(error_message)
        raise e
      end
    end

    private

    def addon_payload(quantity, addon_id)
      {
        subscription_id: current_account.subscription_from_cache.ubx_subscription_id,
        addon_id: addon_id,
        addon_quantity: quantity
      }
    end

    def current_account
      Account.current
    end

    def retrieve_addons(query_params)
      begin
        response = Billing::UbxWrapper.new(nil, Ubx::Constants::ENDPOINTS[:addons], :get, {query_params: query_params }).perform
        JSON.parse(response.body)
      rescue RestClient::ExceptionWithResponse => e
        Rails.logger.error "Exception occurred in retrieve_addons::#{current_account.id}\n#{e.message}\n#{e.http_body}"
        raise(e.response)
      end
    end

    def construct_addon_params(condition, addon_list)
      data = {}
      subscription = current_account.subscription_from_cache
      data[:subscription_id] = subscription.ubx_subscription_id
      data[:currency_code] = subscription.currency_name
      data["id[#{condition}]"] = (condition == 'is') ? addon_list.first : "[#{addon_list.join(',')}]"
      data
    end
  end
end
