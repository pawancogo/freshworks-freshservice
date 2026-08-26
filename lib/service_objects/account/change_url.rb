module ServiceObjects::Account
  class ChangeUrl
    include Helpdesk::ToggleEmailNotification
    attr_accessor :old_url, :new_url

    def initialize(old_url, new_url)
      @old_url = old_url
      @new_url = new_url
    end

    def perform
      return [false, I18n.t('user_onboarding.helpdesk_url.url_not_valid'), ""] if new_url.length < 3 || new_url.length >= 64 || new_url.match(AccountConstants::NAME_REGEX).nil?
      new_url= "#{@new_url}.#{AppConfig[:base_domain][Rails.env]}"
      is_domain_available_global = DomainGenerator.valid_domain_for_change_url?(new_url)
      return [false, I18n.t('user_onboarding.helpdesk_url.url_not_available'), ""] if !is_domain_available_global || old_url == new_url || old_url.downcase == new_url
        Sharding.admin_select_shard_of(old_url) do
          ActiveRecord::Base.transaction do
            current_account = Account.current || Account.find_by(full_domain: old_url)
            current_account.make_current
            system_user = current_account.system_user_from_cache
            unless system_user.nil?
              new_email = system_user.email.sub old_url, new_url
              update_params = { email: new_email  }
              UserUpdateService.new({user_params: update_params, user_id: system_user.id}).call
              system_user.reload
              current_account.clear_system_user_from_cache
            end
            #To avoid making already activated email configs as inactive, setting domain before updating email configs
            current_account.full_domain = new_url
            default_sol_category = current_account.solution_categories.find_by(is_default: 1)
            if default_sol_category
              default_sol_category.description = I18n.t('default_category_description', full_domain: current_account.kbase_email, locale: "en")
              default_sol_category.save(validate: false)
            end
            default_sol_folder = current_account.folders.find_by(is_default: 1)
            if default_sol_folder
              default_sol_folder.description = I18n.t('default_folder_description', full_domain: current_account.kbase_email, locale: "en")
              default_sol_folder.save
            end
            email_configs = current_account.all_email_configs
            email_configs.each do |email_config|
              old_to_email = email_config.to_email
              new_to_email = old_to_email.sub old_url, new_url
              email_config.to_email = new_to_email
              old_reply_email = email_config.reply_email
              new_reply_email = old_reply_email.sub old_url, new_url
              email_config.reply_email = new_reply_email
              email_config.save
            end
            res = current_account.save
            raise ActiveRecord::Rollback unless res
            current_account.main_portal_from_cache.update_main_portal_domain_change_to_fid
            [res, "success", new_url]
          end
        end
    end
  end
end
