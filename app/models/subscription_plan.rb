class SubscriptionPlan < ActiveRecord::Base
  not_sharded
  self.primary_key = :id
  
  include ActionView::Helpers::NumberHelper
  serialize :price, Hash
  
  has_many :subscriptions
  
  has_many :subscription_plan_addons, class_name: "Subscription::PlanAddon"
  has_many :addons, class_name: "Subscription::Addon", through: :subscription_plan_addons,
      source: :subscription_addon
  
  # renewal_period is the number of months to bill at a time
  # default is 1
  validates_numericality_of :renewal_period, :trial_period, only_integer: true, greater_than: 0
  validates_presence_of :name
  
  attr_accessor :discount
  
  
  scope :current, -> { where(classic: false).order('amount asc') }

  after_commit :clear_plans_from_cache
  NON_ASSET_PLANS = {
    7 => "BlossomFeb2018",
    11 => "Starter",
    17 => "BusinessTeamPro",
    16 => "Core"
  }

  SAAS_MANAGEMENT_PLANS = {
    4 => "Estate",
    6 => "Forest",
    9 => "EstateFeb2018",
    10 => "ForestFeb2018",
    13 => "Pro",
    14 => "Enterprise"
  }.deep_freeze

  FR_PROJECT_PLANS = {
    4 => "Estate",
    6 => "Forest",
    9 => "EstateFeb2018",
    10 => "ForestFeb2018",
    13 => "Pro",
    14 => "Enterprise",
    17 => "BusinessTeamPro"
  }

  ITIM_PLANS = {
    12 => "Growth",
    13 => "Pro",
    14 => "Enterprise"
  }

  WLM_PLANS = {
    13 => "Pro",
    14 => "Enterprise"
  }

  FR_PROJECT_ADDON_INFO = {
    addon_id: "fr_project"
  }

  SAAS_ADDON_ID = 'saas_management'.freeze

  BUSINESS_AGENT_ADDON_PLANS = {
    13 => 'Pro',
    14 => 'Enterprise'
  }.freeze

  ITIM_SUPPORTED_PLANS = {
    12 => 'Growth',
    13 => 'Pro',
    14 => 'Enterprise'
  }.freeze

  BUSINESS_AGENT_ADDON_ID = 'business_agents'.freeze

  # TODO: @narendran check this usage in workspace.
  ACCOUNT_PLANS_WITH_IDS = {
    starter: [1, 11],
    growth: [2, 5, 7, 3, 12, 8],
    pro: [4, 13, 9],
    enterprise: [14, 6, 10],
    businessteampro: [17]
  }

  FREDDY_ADDONS = {
    copilot: 'freddy_copilot_freshservice'
  }

  FREDDY_ADDON_PLANS = {
    13 => 'Pro',
    14 => 'Enterprise',
    17 => "BusinessTeamPro"
  }.freeze

  SANDBOX_ADDON_PLANS = {
    14 => 'Enterprise'
  }.freeze

  ROUTE_IQ_PLANS = %i[pro enterprise]

  SKILL_BASED_ROUTING_PLAN = %i[enterprise]

  # id, internal name, external name, queue category for LoadBalancedSidekiqWorker, display_name

  # Only estate and Forest are premium plans. This check is used for freshchat purpose
  SUBSCRIPTION_INFO = [
    [1, :sprout, "Sprout", :free, "Sprout", 1, 'V1', nil],
    [2, :blossom, "Blossom", :paid, "Blossom", 2, 'V1', nil],
    [3, :garden, "Garden", :paid, "Garden", 3, 'V1', nil],
    [4, :estate, "Estate", :premium, "Estate", 4, 'V1', nil],
    [5, :esm, "ESM", :paid, "ESM", 5, 'V1', nil],
    [6, :forest, "Forest", :premium, "Forest", 6, 'V1', nil],
    [7, :blossomfeb2018, "BlossomFeb2018", :paid, "Blossom", 2, 'V2', nil],
    [8, :gardenfeb2018, "GardenFeb2018", :paid, "Garden", 3, 'V2', nil],
    [9, :estatefeb2018, "EstateFeb2018", :premium, "Estate", 4, 'V2', nil],
    [10, :forestfeb2018, "ForestFeb2018", :premium, "Forest", 6, 'V2', nil],
    [11, :starter, "Starter", :paid, "Starter", 2, 'V3', nil],
    [12, :growth, "Growth", :paid, "Growth", 3, 'V3', nil ],
    [13, :pro, "Pro", :premium, "Pro", 4, 'V3', nil],
    [14, :enterprise, "Enterprise", :premium, "Enterprise", 6, 'V3', nil],
    [16, :core, "Core", :paid, "Core", 3.5, 'V3', nil],
    [17, :businessteampro, "BusinessTeamPro", :paid, "Pro", 3.5, 'V3', 'businessteam'] # [id, plan_id(product_name from the cb +plan_name), plan_name, status, display_name, version, product_name (fresservice / businessteam / etc..)] Same data should be created in db
  ].deep_freeze

  SOLUTION_FOLDER_HIERARCHY = {
    pro: 13,
    enterprise: 14,
    core: 16
  }.freeze

  SUBSCRIPTION_PLANS = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[1], info[2]]
  end].deep_freeze

  SUBSCRIPTION_PLAN_IDS = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[0], info[2]]
  end].deep_freeze

  MSP_PLAN_IDS = [16]
  ESM_CLOUD_PLAN_IDS = [17]
  ITSM_PLAN_IDS = (1..14).to_a + ESM_CLOUD_PLAN_IDS
  
  SUBSCRIPTION_PLAN_NAME_BY_ID = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[0],info[4]]
  end].deep_freeze

  SUBSCRIPTION_PLAN_ID_VS_QUEUE_TYPE = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[0], info[3]]
  end].deep_freeze

  # 2 - indices both old & new blossom, 3 - Old & new Garden etc.
  SUBSCRIPTION_PLAN_BY_ID = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[0],info[5]]
  end].deep_freeze

  SUBSCRIPTION_PLANS_ID_BY_PLAN = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[1], info[0]]
  end].deep_freeze

  SUBSCRIPTION_PLANS_VERSION_BY_NAME = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[1], info[6]]
  end].deep_freeze

  SUBSCRIPTION_PLANS_VERSION_BY_ID = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[0], info[6]]
  end].deep_freeze

  SUBSCRIPTION_PLANS_PRODUCT_BY_ID = Hash[SUBSCRIPTION_INFO.map do |info|
    [info[0], info[7]]
  end].deep_freeze

  PRODUCT_DISPLAY_NAMES_BY_CLOUD = {
    itsm: 'Freshservice',
    esm: 'Freshservice for Business Teams',
    msp: 'Freshservice for MSPs'
  }.freeze

  SUBSCRIPTION_ITIM_PLAN_BY_ITIM_ADDON_ID = {
    'Freshservice IT Infra Mgmt Growth' => :it_infra_mgmt_growth,
    'Freshservice IT Infra Mgmt Pro' => :it_infra_mgmt_pro,
    'Freshservice IT Infra Mgmt Enterprise' => :it_infra_mgmt_enterprise,
  }

  # ---------------   MODULE VS PLANS MAPPING

  # {6=>"Forest", 10=>"Forest", 14=>"Enterprise"}
  ML_TFS_PLANS = SUBSCRIPTION_PLAN_NAME_BY_ID.select { |_, v| %w(Forest Enterprise).include?(v) }

  ML_TFS_PRO_PLAN = {
    13 => 'Pro'
  }.freeze

  # {4=>"Estate", 6=>"Forest", 9=>"Estate", 10=>"Forest", 13=>"Pro", 14=>"Enterprise"}
  RFC_ALLOWED_PLANS = SUBSCRIPTION_PLAN_NAME_BY_ID.select { |_, v| %w(Estate Forest Pro Enterprise).include?(v) }

  # ---------------   MODULE VS PLANS MAPPING ENDS HERE

  BILLING_CYCLE = [
    [ :annual,     I18n.t("subscription_plan.billing_cycle.annual"),    12 ],
    [ :six_month,  I18n.t("subscription_plan.billing_cycle.sixmonth"),  6 ],
    [ :quarterly,  I18n.t("subscription_plan.billing_cycle.quarterly"),  3 ],
    [ :monthly,    I18n.t("subscription_plan.billing_cycle.monthly"),    1 ]
  ]

  BILLING_CYCLE_OPTIONS = BILLING_CYCLE.map { |i| [i[1], i[2]] }
  BILLING_CYCLE_NAMES_BY_KEY = Hash[BILLING_CYCLE.map { |i| [i[2], i[1]] }]
  BILLING_CYCLE_KEYS_BY_TOKEN = Hash[BILLING_CYCLE.map { |i| [i[0], i[2]] }]
  BILLING_CYCLE_TOKEN_BY_KEYS = Hash[BILLING_CYCLE.map { |i| [i[2], i[0]] }]
  
  BILLING_CYCLE_DISCOUNT = {
    SUBSCRIPTION_PLANS[:premium] => { 
      BILLING_CYCLE_KEYS_BY_TOKEN[:annual] => 0.85, BILLING_CYCLE_KEYS_BY_TOKEN[:six_month] => 0.95 },
    SUBSCRIPTION_PLANS[:pro] => { 
      BILLING_CYCLE_KEYS_BY_TOKEN[:annual] => 0.85, BILLING_CYCLE_KEYS_BY_TOKEN[:six_month] => 0.95 },
    SUBSCRIPTION_PLANS[:basic] => { },
    SUBSCRIPTION_PLANS[:estate] => { 
      BILLING_CYCLE_KEYS_BY_TOKEN[:annual] => 0.82, BILLING_CYCLE_KEYS_BY_TOKEN[:six_month] => 0.90 },
    SUBSCRIPTION_PLANS[:garden] => { 
      BILLING_CYCLE_KEYS_BY_TOKEN[:annual] => 0.85, BILLING_CYCLE_KEYS_BY_TOKEN[:six_month] => 0.95 },
    SUBSCRIPTION_PLANS[:blossom] => { 
      BILLING_CYCLE_KEYS_BY_TOKEN[:annual] => 0.85, BILLING_CYCLE_KEYS_BY_TOKEN[:six_month] => 0.95 },
    SUBSCRIPTION_PLANS[:estate_classic] => { 
      BILLING_CYCLE_KEYS_BY_TOKEN[:annual] => 0.82, BILLING_CYCLE_KEYS_BY_TOKEN[:six_month] => 0.90 },
    SUBSCRIPTION_PLANS[:garden_classic] => { 
      BILLING_CYCLE_KEYS_BY_TOKEN[:annual] => 0.85, BILLING_CYCLE_KEYS_BY_TOKEN[:six_month] => 0.95 },
    SUBSCRIPTION_PLANS[:blossom_classic] => { 
      BILLING_CYCLE_KEYS_BY_TOKEN[:annual] => 0.85, BILLING_CYCLE_KEYS_BY_TOKEN[:six_month] => 0.95 },
    SUBSCRIPTION_PLANS[:sprout] => { },
    SUBSCRIPTION_PLANS[:sprout_classic] => { }
  }

  PLAN_FREE_ASSETS = { 
    sprout: 100, 
    blossom: 100, 
    garden: 100, 
    estate: 100, 
    forest: 100,
    blossomfeb2018: 0,
    gardenfeb2018: 100,
    estatefeb2018: 100,
    forestfeb2018: 100,
    starter: 0,
    growth: 100,
    pro: 100,
    enterprise: 100,
    core: 0,
    businessteampro: 0
  }

  # This is for reference of the limit that are being maintained in redis. We can use this to set back to redis incase removed.
  PLAN_MIN_API_LIMITS = {
    "1": {overall_limit: 80, agent_list: 25, contact_list: 25, ticket_create: 30, ticket_list: 25, ticket_show: 30, ticket_update: 30, asset_list: 25, asset_update: 30, itam_limit: 200},
    "2": {overall_limit: 100, agent_list: 40, contact_list: 40, ticket_create: 50, ticket_list: 40, ticket_show: 50, ticket_update: 50, asset_list: 40, asset_update: 50, itam_limit: 200},
    "3": {overall_limit: 200, agent_list: 70, contact_list: 70, ticket_create: 80, ticket_list: 70, ticket_show: 80, ticket_update: 80, asset_list: 70, asset_update: 80, itam_limit: 200},
    "4": {overall_limit: 400, agent_list: 120, contact_list: 120, ticket_create: 140, ticket_list: 120, ticket_show: 140, ticket_update: 140, asset_list: 120, asset_update: 140, itam_limit: 400},
    "6": {overall_limit: 500, agent_list: 140, contact_list: 140, ticket_create: 160, ticket_list: 140, ticket_show: 160, ticket_update: 160, asset_list: 140, asset_update: 160, itam_limit: 500},
    "7": {overall_limit: 100, agent_list: 40, contact_list: 40, ticket_create: 50, ticket_list: 40, ticket_show: 50, ticket_update: 50, asset_list: 40, asset_update: 50, itam_limit: 200},
    "8": {overall_limit: 200, agent_list: 70, contact_list: 70, ticket_create: 80, ticket_list: 70, ticket_show: 80, ticket_update: 80, asset_list: 70, asset_update: 80, itam_limit: 200},
    "9": {overall_limit: 400, agent_list: 120, contact_list: 120, ticket_create: 140, ticket_list: 120, ticket_show: 140, ticket_update: 140, asset_list: 120, asset_update: 140, itam_limit: 400},
    "10": {overall_limit: 500, agent_list: 140, contact_list: 140, ticket_create: 160, ticket_list: 140, ticket_show: 160, ticket_update: 160, asset_list: 140, asset_update: 160, itam_limit: 500},
    "11": {overall_limit: 100, agent_list: 40, contact_list: 40, ticket_create: 50, ticket_list: 40, ticket_show: 50, ticket_update: 50, asset_list: 40, asset_update: 50, itam_limit: 200},
    "12": {overall_limit: 200, agent_list: 70, contact_list: 70, ticket_create: 80, ticket_list: 70, ticket_show: 80, ticket_update: 80, asset_list: 70, asset_update: 80, itam_limit: 200},
    "13": {overall_limit: 400, agent_list: 120, contact_list: 120, ticket_create: 140, ticket_list: 120, ticket_show: 140, ticket_update: 140, asset_list: 120, asset_update: 140, itam_limit: 400},
    "14": {overall_limit: 500, agent_list: 140, contact_list: 140, ticket_create: 160, ticket_list: 140, ticket_show: 160, ticket_update: 160, asset_list: 140, asset_update: 160, itam_limit: 500},
    "16": {overall_limit: 200, agent_list: 70, contact_list: 70, ticket_create: 80, ticket_list: 70, ticket_show: 80, ticket_update: 80, asset_list: 70, asset_update: 80, itam_limit: 200},
    "17": {overall_limit: 200, agent_list: 70, contact_list: 70, ticket_create: 80, ticket_list: 70, ticket_show: 80, ticket_update: 80, asset_list: 70, asset_update: 80, itam_limit: 200}
  }

  ADDON_API_PACK_LIMITS = {
    "1": { overall_limit: 1000, agent_list: 180, contact_list: 180, ticket_create: 300, ticket_list: 180, ticket_show: 300, ticket_update: 300, asset_list: 180, asset_update: 300 },
    "2": { overall_limit: 2000, agent_list: 480, contact_list: 480, ticket_create: 600, ticket_list: 480, ticket_show: 600, ticket_update: 600, asset_list: 480, asset_update: 600 }
  }

  # Freshservice and Freshrelease project management features (:project and :fr_project) are take out of the PLANS_AND_FEATURES constant
  # for seperate handling. one of the two will be given to any of the below mentioned plans based on a set of conditions during signup and plan change.
  PM_PLANS = [:estate, :forest, :estatefeb2018, :forestfeb2018, :pro, :enterprise, :businessteampro]

  REPORTS_ERM_HIGHER_PLANS = [:estate, :forest, :estatefeb2018, :forestfeb2018, :pro, :enterprise]
  def self.premium?(plan_id)
    SUBSCRIPTION_PLAN_ID_VS_QUEUE_TYPE[plan_id].eql?(:premium)
  end

  # Since the BILLING_CYCLE constant is initialized as part of initlizer before loading the translation, it has translation missing as string in the constant
  # So defining below methods to translate and construct hash dynamically based on language selected
  def self.billing_cycle
    [
      [ :annual,     I18n.t("subscription_plan.billing_cycle.annual"),    12 ],
      [ :six_month,  I18n.t("subscription_plan.billing_cycle.sixmonth"),  6 ],
      [ :quarterly,  I18n.t("subscription_plan.billing_cycle.quarterly"),  3 ],
      [ :monthly,    I18n.t("subscription_plan.billing_cycle.monthly"),    1 ]
    ]
  end

  def self.billing_cycle_names_by_key
    Hash[billing_cycle.map { |i| [i[2], i[1]] }]
  end

  def self.billing_cycle_by_id
    Hash[billing_cycle.map { |i| [i[2], i[0]] }]
  end
  
  def canon_name
    SUBSCRIPTION_PLANS_ID_BY_PLAN.key(id)
  end

  def setup_amount(include_discount = true)
    raw_amount = self[:setup_amount]
    has_setup_amount = raw_amount.present? && !raw_amount.zero?
    (include_discount && has_setup_amount && @discount && @discount.apply_to_setup?) ? raw_amount - @discount.calculate(raw_amount) : raw_amount
  end

  def trial_period(include_discount = true)
    include_discount && @discount ? self[:trial_period] + @discount.trial_period_extension : self[:trial_period]
  end
  
  def revenues
    @revenues ||= subscriptions.group('subscriptions.state').sum(:amount)
  end

  def free_plan?
    name == SUBSCRIPTION_PLANS[:free]
  end

  def free_assets
    PLAN_FREE_ASSETS[self.name.downcase.to_sym] 
  end
  
  def self.get_plan_features(s_plan,include_plan=false)
    plan_features = Account::PLANS_AND_FEATURES[s_plan]
    inherited_features = get_plan_features(plan_features[:inherits].first,include_plan) if plan_features[:inherits]
    feature_list = include_plan ? (plan_features[:features] + [s_plan]) : plan_features[:features] 
    inherited_features ? (inherited_features + feature_list) : (feature_list)
  end

  def self.from_cache
    Cache::Memcache::Global.subscription_plans_from_cache
  end

  def clear_plans_from_cache
    Cache::Memcache::Global.clear_subscription_plans_from_cache
  end

  def self.esm_cloud?(plan_id)
    ESM_CLOUD_PLAN_IDS.include?(plan_id)
  end

  def self.product_display_name(plan_id)
    cloud_type =
      if ESM_CLOUD_PLAN_IDS.include?(plan_id)
        :esm
      elsif MSP_PLAN_IDS.include?(plan_id)
        :msp
      elsif (ITSM_PLAN_IDS - ESM_CLOUD_PLAN_IDS).include?(plan_id)
        :itsm
      end
    PRODUCT_DISPLAY_NAMES_BY_CLOUD[cloud_type]
  end

  # @return [String] Formatted plan display name with product name. Eg: Freshservice Pro, Freshservice for Business Teams Pro
  def self.display_name_with_product(plan_id)
    plan_name = self::SUBSCRIPTION_PLAN_NAME_BY_ID[plan_id]
    product_display_name(plan_id) + " #{plan_name}"
  end

  # @return [String] Formatted plan display name with product name if esm cloud plan else just plan display name
  def self.formatted_plan_display_name(plan_id)
    SubscriptionPlan.esm_cloud?(plan_id) ? display_name_with_product(plan_id) : self::SUBSCRIPTION_PLAN_NAME_BY_ID[plan_id]
  end
end
