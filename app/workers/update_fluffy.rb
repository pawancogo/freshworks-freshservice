# frozen_string_literal: true
class UpdateFluffy < BaseWorker
  include Helpdesk::ApiMethods

  COMMON_WHITELIST_LABEL = "FS-COMMON-WHITELIST"

  sidekiq_options queue: :fluffy, retry: 3

  def perform(args)
    send(args[:action], args)
  end

  private

    def create_account(args)
      full_domain = args[:new_domain] || Account.current.full_domain
      api_instance = Fluffy::AccountsV2Api.new
      account_hash = {name: full_domain, limit: api_min_limit[:total], account_id: Account.current.id, granularity: 'MINUTE'}
      account_hash[:account_paths] = api_min_limit[:paths]
      opts = {
        account_v2: Fluffy::AccountV2.new(account_hash)
      }
      api_instance.add_application(opts)
      $rate_limit.srem(Redis::RedisKeys::FLUFFY_SIGNUP_PROGRESS, Account.current.id) if args[:from_throttler]
    end

    def update_account(args)
      api_instance = Fluffy::AccountsV2Api.new
      account_hash = {name: Account.current.full_domain, limit: api_min_limit[:total], account_id: Account.current.id, granularity: 'MINUTE'}
      account_hash[:account_paths] = api_min_limit[:paths]
      fluffy_account = Fluffy::AccountV2.new(account_hash)
      api_instance.update_application(Account.current.full_domain, fluffy_account)
    end

    def delete_account(args)
      api_instance = Fluffy::AccountsV2Api.new
      opts = {
        product: "FRESHSERVICE"
      }
      api_instance.delete_account(args[:old_domain], opts)
    end

    def change_domain(args)
      delete_account args
      create_account args
    end

    def whitelist_ip(args)
      ip = args[:ip]
      rules = get_all_whitelisting_rules
      if rules.empty?
        create_new_whitelisting_rules(ip)
      else
        rules.each_with_index do |rule, i|
          rules[i].ips << ip if rule.label == COMMON_WHITELIST_LABEL
        end
        update_whitelisting_rules(rules)
      end
    end

    def api_min_limit
      @limit_min_hash ||= account_api_min_limit || plan_api_min_limit || default_api_min_limit
    end

    def get_all_whitelisting_rules
      begin
        api_instance = Fluffy::BlacklistingApi.new
        opts = {
          product: 'FRESHSERVICE'
        }
        return api_instance.get_all_rules(opts)
      rescue Fluffy::ApiError
        return []
      end
    end

    def create_new_whitelisting_rules(ip)
      rules = [{
                label: COMMON_WHITELIST_LABEL,
                type: "WHITELIST",
                domain_matcher: [{verb_type: "STARTS_WITH"}],
                url_matcher: [{verb_type: "EXCEPT", value: "/api/"}], # To skip whitelist for public and private apis
                ips: [ip]
              }]
      api_instance = Fluffy::BlacklistingApi.new
      opts = {
        blacklisting_rule: rules
      }
      api_instance.create_rules(opts)
    end

    def update_whitelisting_rules(updated_rules)
      api_instance = Fluffy::BlacklistingApi.new
      api_instance.update_rules(updated_rules)
    end
end
