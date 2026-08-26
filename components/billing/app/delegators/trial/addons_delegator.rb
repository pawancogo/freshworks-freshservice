# frozen_string_literal: true
module Trial
  class AddonsDelegator < BaseDelegator
    include Trial::Helper::SubscriptionsHelper
    attr_reader :addons
    validate :create_addon_validation, on: :create
    validate :cancel_addon_validation, on: :cancel

    def initialize(record)
      super(record)
      @addons = record[:addons]
    end

    private

    def create_addon_validation
      addons.each do |addon|
        return if errors.present?
        return trial_addon_error(:addon_not_supported, addon[:id]) unless addon_supported?(addon[:id].to_sym)
        trial_addon_error(:addon_already_active, addon[:id]) if addon_already_active?(addon)
      end
    end

    def cancel_addon_validation
      addons.each do |addon|
        return if errors.present?
        trial_addon_error(:addon_not_active, addon[:id]) unless current_account.addon_trial_enabled?(addon[:id])
      end
    end
    
    def trial_addon_error(error, addon)
      error_msg = "#{error}_#{addon}".to_sym
      errors.add(error_msg, error, addon: addon.to_s)
    end
    
    def addon_supported?(addon)
      Ubx::Constants::ENTITIES_HANDLER[addon].eligible_for_trial_addon?
    end

    def addon_already_active?(addon)
      current_account.addons_from_cache[addon[:id].to_sym].present?
    end

    def current_account
      @account ||= Account.current
    end
  end
end
