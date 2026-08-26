# frozen_string_literal: true
class Billing::Service::SubscriptionService
  class << self
    def retrieve_subscription
      begin
        url = Ubx::Constants::ENDPOINTS[:subscription] % {ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
        ubx_wrapper = Billing::UbxWrapper.new(nil, url, :get)
        response = ubx_wrapper.perform
        JSON.parse(response.body)
      rescue RestClient::ExceptionWithResponse => e
        Rails.logger.info "Error while retrieving subscription: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}"
        raise(e.response)
      end
    end

    def retrieve_scheduled_changes
      url = Ubx::Constants::ENDPOINTS[:retrieve_with_scheduled_changes] % { ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
      response = Billing::UbxWrapper.new(nil, url, :get).perform
      JSON.parse(response.body).deep_symbolize_keys.dig(:subscription)
    end

    def remove_addon(addon_id)
      cb_sub = retrieve_subscription
      return unless (existing_addon_list = cb_sub.dig('subscription', 'addons'))
      counter, resync = 0, false
      addons_hash = existing_addon_list.each_with_object({}) do |addon, result|
        if addon['id'] == addon_id
          resync = true
        else
          construct_addon(addon.symbolize_keys, result, counter)
          counter += 1
        end
      end
      return unless resync
      update_subscription(addons_hash.merge(replace_addon_list: true))
    end

    def update_subscription(params = {})
      begin
        url = Ubx::Constants::ENDPOINTS[:subscription] % {ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
        Billing::UbxWrapper.new(params, url, :post).perform
      rescue RestClient::ExceptionWithResponse => e
        Rails.logger.info "Error while updating subscription: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}"
        raise(e.response)
      end
    end

    def schedule_cancellation
      begin
        data = { end_of_term: current_account.subscription_from_cache.active? }
        url = Ubx::Constants::ENDPOINTS[:cancel_subscription] % { ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
        response = Billing::UbxWrapper.new(data, url, :post).perform
        current_account.set_subscription_cancel_revertible_key if current_account.subscription.active?
      rescue RestClient::ExceptionWithResponse => e
        Rails.logger.info "Error when scheduling cancellation: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}"
        raise(e.response)
      end
      return JSON.parse(response.body)
    end

    def remove_scheduled_change_or_cancellation
      return false unless (subscription_config = ::Config.scheduled_subscription_config)
      removal_event = { cancellation: 'cancellation', subscription_changes: 'changes' }
      begin
        event = "remove_scheduled_#{removal_event[subscription_config[:request_type].to_sym]}".to_sym
        url = Ubx::Constants::ENDPOINTS[event] % { ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
        response = Billing::UbxWrapper.new(nil, url, :post).perform
      rescue RestClient::ExceptionWithResponse => e
        Rails.logger.info "Error removing scheduled #{removal_event[subscription_config[:request_type].to_sym]} - Error: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}"
        raise(e.response)
      end
      current_account.set_scheduled_cancellation_removal_key if subscription_config[:request_type] == Ubx::Constants::SUBSCRIPTION_CANCELLATION
      return true
    end

    def renewal_estimate
      url = Ubx::Constants::ENDPOINTS[:renewal_estimate] % { ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
      ubx_wrapper = Billing::UbxWrapper.new(nil, url , :get)
      response = ubx_wrapper.perform
      return JSON.parse(response.body).deep_symbolize_keys if response.code == 200
      false
    end

    def update_bundle_details(freshid_bundle_id)
      url = Ubx::Constants::ENDPOINTS[:update_bundle] % { ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
      payload = { bundle_id: freshid_bundle_id, bundle_type_id: FRESH_ID_V2_CONFIG[:bundle_type_identifier] }
      Rails.logger.info("Update bundle triggered for account_id=#{current_account.id}, subscription_id=#{current_account.subscription_from_cache.ubx_subscription_id}, payload=#{payload}")
      ubx_wrapper = Billing::UbxWrapper.new(payload, url , :post)
      ubx_wrapper.perform
    end

    def switch_currency(currency)
      begin
        url = Ubx::Constants::ENDPOINTS[:switch_currency] % { ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
        Billing::UbxWrapper.new(construct_request_data(currency).merge(product_misc: JSON.generate({ skip_validation: true, skip_offline_validation: true })), url, :post).perform
      rescue RestClient::ExceptionWithResponse => e
        Rails.logger.error "Exception occurred in switching currency::#{current_account.id}\n#{e.message}\n#{e.http_body}"
        return e.response
      end
    end

    def construct_request_data(currency)
      current_subscription = retrieve_subscription.deep_symbolize_keys
      new_currency = ::Subscription::Currency.find_by(name: currency)
      request_data = {
        new_access_key:  current_account.unified_billing_enabled? ? Billing::UBX_CONFIG['unified_billing']['access_token'] : Billing::UBX_CONFIG['access_token'][new_currency.id],
        plan_id: switch_plan_id(current_subscription.dig(:subscription, :plan_id), new_currency.name),
        retain_addons: true,
        plan_quantity: current_subscription.dig(:subscription, :plan_quantity),
        currency_code: new_currency.name
      }
      request_data
    end

    def switch_plan_id(new_plan_id, new_currency)
      if SubscriptionPlan::SUBSCRIPTION_PLANS_PRODUCT_BY_ID[current_account.subscription_from_cache.subscription_plan_id]
        new_plan_id.gsub(current_account.currency_name.downcase, new_currency.downcase)
      else
        new_plan_id
      end
    end

    def ubx_vendor_id(account = Account.current)
      ubx_subscription_id = account.subscription_from_cache.ubx_subscription_id
      begin
        if ubx_subscription_id
          retrieve_ubx_vendor_id(ubx_subscription_id)
        else
          log("FAILURE_UBX_SUBSCRIPTION_ID_IS_NIL_#{account.id}", "Ubx_subscription_id is not present for #{account.id}")
          # in case of absence of ubx_subscription_id returning nil value for ubx_vendor_id
          nil
        end
      rescue Exception => e
        log("FETCHING_VENDOR_ID_FAILURE_#{account.id}", "Exception occurred while fetching vendor_id for #{account.id}:\n error: #{e.backtrace}")
        NewRelic::Agent.notice_error(e, { error_desc: "Error while saving fetching vendor_id for - #{account.id}" })
        # raising error to return nil value from ubx_vendor_id cache and to avoid setting nullobject to the cache
        raise(e.response)
      end
    end

    private

    def addon_payload(addon_list)
      addon_data = {}
      addon_list.each_with_index do |addon, index|
        addon_data = addon_data.merge({"addons[id][#{index}]": addon[:id], "addons[quantity][#{index}]": addon[:quantity], "addons[unit_price][#{index}]": addon[:unit_price]})
      end
      addon_data
    end

    def construct_addons(addons, data)
      addons.each_with_index do |addon, index|
        data["addons[id][#{index}]"] = addon[:id]
        data["addons[quantity][#{index}]"] = addon[:quantity]
      end
    end

    def construct_addon(addon, result, counter)
      result["addons[id][#{counter}]"] = addon[:id]
      result["addons[quantity][#{counter}]"] = addon[:quantity]
      result["addons[unit_price][#{counter}]"] = addon[:unit_price] if addon[:unit_price]
    end

    def current_account
      Account.current
    end

    def log(tag = nil, msg = nil, type = :error)
      Rails.logger.tagged(tag) { Rails.logger.send(type, msg) }
    end

    def retrieve_ubx_vendor_id(ubx_subscription_id)
      url = Ubx::Constants::ENDPOINTS[:vendor_id] % { ubx_subscription_id: ubx_subscription_id }
      ubx_wrapper = Billing::UbxWrapper.new(nil, url, :get)
      response = ubx_wrapper.perform
      JSON.parse(response.body)["vendor_id"]
    end
  end
end
