class AccountBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :name, :admin_email, :full_domain
  end

  view :skeleton do
    fields :admin_first_name, :admin_last_name, :admin_phone, :fs_cookie, :time_zone, :time_format, :max_workspaces_limit
    field :is_sandbox_account?, name: :sandbox_account
    field :mode do |account|
      account.msp_enabled? ? AccountConstants::MODE[:msp] : AccountConstants::MODE[:service_desk]
    end
    field(:analytics_opt_in) { |account| account.is_analytics_enabled? }
    field(:primary_language) { |account| account.language }
    field(:cname) { |account| account.main_portal_from_cache.portal_url }
    field(:date_format) { |account| AccountConstants::DATEFORMATS[account.date_format] }
    field( :bundle_id ) { |account| account.freshid_bundle_id }
    field(:fr_account_id) { |account| account.fr_app.nil? ? nil : account.fr_app.configs[:inputs][:fr_account_id] }
    field(:organisation_id) { |account| account.organisation&.org_uid }
    field(:freshid_account_id) { |account| account.freshid_account_id }
    field(:sku_names) { |account| account.itam_powered_from_device42? ? ["D42"] : ["Default"] }
  end

  view :central_heavy_fields do
    field :get_misc_param, name: :misc, if: ->(_field_name, account, _options) { account.get_misc_param.present? }
  end

  view :central_associations do
    association :subscription, blueprint: SubscriptionBlueprint, view: :associated_skeleton
    association :conversion_metric, blueprint: ConversionMetricBlueprint, view: :associated_skeleton
  end

  view :languages do
    field(:id) { |language| language[:code] }
    field(:value) { |language| Language.by_code(language[:code] ).name }
    field(:primary, if: ->(language, _options) { language[:primary] })  { |language| language[:primary] }
  end

  view :basic do
    fields :id, :name, :full_domain
    field(:cname) { |account| account.main_portal&.portal_url }
  end

  view :account_features_list do
    field :id, name: :account_id

    field :plan_name

    field :features do |account|
      build_feature_names(account)
    end
  end

  def self.build_feature_names(account)
    feature_cache = account.feature_from_cache

    gated = AccountFeatures::API_GATED_FEATURE_MAPPING.each_with_object([]) do |(api_name, required_features), list|
      list << api_name if required_features.all? { |sym| feature_cache.key?(sym) }
    end

    AccountFeatures::API_NON_GATED_FEATURES + gated
  end
end
