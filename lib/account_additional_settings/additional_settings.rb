module AccountAdditionalSettings::AdditionalSettings

  include AccountConstants
  
  def email_template_settings
    (self.additional_settings.is_a?(Hash) and self.additional_settings[:email_template]) ? 
        self.additional_settings[:email_template] : DEFAULTS_FONT_SETTINGS[:email_template]
  end

  def ticket_sharing_configs
    {
      ticket_sharing_public_url: additional_settings.fetch(:ticket_sharing_public_url, true),
      ticket_sharing_restricted_group_or_workspace: additional_settings.fetch(:ticket_sharing_restricted_group_or_workspace, false),
      ticket_sharing_for_requester_option: additional_settings.fetch(:ticket_sharing_for_requester_option, 'all_users')
    }
  end

  def font_settings=(settings = {})
    additional_settings = self.additional_settings
    email_template = (self.email_template_settings || {}).merge(settings)

    unless additional_settings.nil?
      additional_settings[:email_template] = email_template
      self.save
    else
      self.update(:additional_settings =>  { :email_template => email_template }) 
    end
  end

  def set_payment_preference(paid_by_reseller)
    paid_by_reseller = paid_by_reseller.try(:to_bool) || false
    additional_settings =  self.additional_settings.merge({paid_by_reseller: paid_by_reseller})
    update(:additional_settings => additional_settings)
  end

  def get_catalog_category_sort_order(current_account)
    current_account.account_additional_settings_from_cache.additional_settings[:catalog_category_sort_order] || Catalog::Category::CATEGORY_SORT_ORDER[:az]
  end

  def set_catalog_category_sort_order(current_account, order_by)
    return unless Catalog::Category::CATEGORY_SORT_ORDER.key?(order_by.to_sym)
      current_account.account_additional_settings.update_additional_settings({catalog_category_sort_order: order_by})
  end
end
