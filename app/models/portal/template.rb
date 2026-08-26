class Portal::Template < ApplicationRecord    

  self.table_name =  "portal_templates"
  self.primary_key = :id

  include Redis::PortalRedis
  include ::SupportPortalCacheUpdation

  belongs_to_account
  belongs_to :portal
  validate :validate_preferences

  has_many :pages, -> { pages }, class_name: 'Portal::Page', dependent: :destroy

  serialize :preferences, Hash

  before_create :set_defaults
  after_commit :clear_memcache_cache

  # TODO: Portal V2 - Change this to Hash as part of multi template approach(portal.rb)
  TEMPLATE_MAPPING = [
    [:header, "portal/header.portal", "public/hbs-templates/support_v2/layout/header.hbs"],
    [:footer, "portal/footer.portal", "public/hbs-templates/support_v2/layout/footer.hbs"],
    [:layout, "portal/layout.portal", "public/hbs-templates/support_v2/layout/page_layout.hbs"],
    [:head, "portal/head.portal", "app/views/layouts/support_v2/head.html"]
  ]

  TEMPLATE_MAPPING_RAILS3 = [ 
    [:header,  "portal/header", :portal],    
    [:footer,  "portal/footer", :portal],
    [:layout,  "portal/layout", :portal],
    [:head,    "portal/head", :portal]
  ]

  TEMPLATE_MAPPING_FILE_BY_TOKEN = Hash[*TEMPLATE_MAPPING.map { |i| [i[0], i[1]] }.flatten]
  TEMPLATE_OPTIONS = Portal::Template::TEMPLATE_MAPPING.map { |i| i[0] }

  DEFAULT_SUPPORT_V2_HEAD = File.read("app/views/layouts/support_v2/head.html")

  DEFAULT_PREFERENCES = {
    v1: { bg_color: "#ffffff", header_color: "#ffffff", help_center_color: "#ffffff",
      footer_color: "#ffffff", tab_color: "#24364a", tab_hover_color: "#0d7387",
      btn_background: "#6d6d6d",  btn_primary_background: "#24364a", baseFont: "Roboto",
      textColor: "#666666", headingsFont: "Roboto",  headingsColor: "#505050",
      linkColor: "#206dd1", linkColorHover: "#036690", inputFocusRingColor: "#f4af1a",
      nonResponsive: "false" },
    v2: { bg_color: "#ebeff3", header_color: "#ffffff", footer_color: "#ffffff", baseFont: "Roboto",
      textColor: "#12344d", headingsFont: "Roboto", headingsColor: "#12344d", secondaryFont: "Roboto",
      secondaryColor: "#475867", linkColor: "#2C5CC5", linkColorHover: "#283da5", nav_background: "#ffffff",
      nav_active: "#2C5CC5", nav_hover: "#ebeff3", nonResponsive: "false", fontWeightSemibold: "600", fontWeightBold: "700",
      headingsWeightSemibold: "600", headingsWeightBold: "700", secondaryWeightSemibold: "600", secondaryWeightBold: "700" }
  }.deep_freeze

  FONT_PREFERENCES = [:baseFont, :headingsFont, :secondaryFont].freeze

  NON_COLOR_PREFERENCES = [:baseFont, :headingsFont, :nonResponsive, :secondaryFont,
                           :fontWeightSemibold, :fontWeightBold, :headingsWeightSemibold, :headingsWeightBold,
                           :secondaryWeightSemibold, :secondaryWeightBold].freeze

  def default_preferences
    DEFAULT_PREFERENCES[version]
  end

  def reset_to_default
    account.unset_support_v2
    self.pages.each(&:destroy)
    self.preferences = default_preferences
    self.header = nil
    self.footer = nil
    self.custom_css = nil
    self.layout = nil
    self.head = nil
    self.save
    clear_cache!
    Portal::Page.page_type_options.map do |page|
      page_label = page[0]
      clear_page_cache!(page_label)
    end
    api_v1_deprecation_redis_service.reset_api_v1_redis
  end

  def draft!
    set_portal_redis_key(draft_key, Marshal.dump(self))
  end

  def get_draft
    return @draft if defined?(@draft)
    cached_template = get_portal_redis_key(draft_key)
    @draft = Marshal.load(cached_template) rescue nil
  end

  def soft_reset!(keys)
    cached_template = get_draft
    if cached_template
      db_template = portal.template.reload
      keys.each { |key| cached_template[key.to_sym] = db_template[key.to_sym] }
      cached_template.draft!
      clear_cache! if cached_template.changes.blank?
    end
  end

  def publish!
    self.updated_at = Time.current
    self.save
    pages_from_cache.each do |key, draft_page|
      draft_page.save
      clear_page_cache!(key)
    end
    clear_cache!
    portal.clear_preview!
    api_v1_deprecation_redis_service.update_api_v1_redis
  end

  def page_from_cache(page_label)
    key = draft_key(page_label)
    cached_page = get_portal_redis_key(key)
    begin
      Marshal.load(cached_page) if cached_page
    rescue => e
      Rails.logger.error "Rescue in page_from_cache - #{Thread.current[:message_uuid]}, #{e.message},
                          page_label: #{page_label}, key: #{key}, cached_page: #{cached_page}"
      nil
    end
  end

  def pages_from_cache
    cached_pages = {}
    Portal::Page.page_type_options.map do |page|
      page_label = page[0]
      draft_page = page_from_cache(page_label)
      cached_pages[page_label] = draft_page if draft_page
    end
    cached_pages
  end

  def clear_cache!
    remove_portal_redis_key(draft_key)
  end

  def cache_page(page_label, page)
    key = draft_key(page_label)
    set_portal_redis_key(key, Marshal.dump(page))
  end

  def clear_page_cache!(page_label)
    remove_portal_redis_key(draft_key(page_label))
  end

  def validate_preferences
    pref = default_preferences.keys - Portal::Template::NON_COLOR_PREFERENCES
    preferences.each do |key, value|
      next if value.blank? || pref.exclude?(key.to_sym)
      errors.add(:base, "Please enter a valid hex color value.") and return false unless value =~ Portal::HEX_COLOR_REGEX
    end
  end

  def fetch_page_by_type(type)
    MemcacheKeys.fetch(type_cache_key(type)) { Portal::Page.pages.order(:id).find_by(account_id: account_id, template_id: id, page_type: type) || false }
  end

  def clear_cache_for_type(type)
    MemcacheKeys.delete_from_cache(type_cache_key(type))
  end

  def as_blueprint(options = {})
    Portal::TemplatesBlueprint.render_as_json(self, options)
  end

  def version
    return @_version if defined?(@_version)
    @_version = account.support_v2_enabled? ? :v2 : :v1
  end

  private
    def draft_key(label = "cosmetic")
      return v2_draft_key(label) if Account.current.support_v2_enabled?
      Redis::RedisKeys::PORTAL_PREVIEW % {:account_id => self.account_id, 
                        :template_id => self.id, 
                        :label => label,
                        :user_id => User.current.id }
    end

    def v2_draft_key(label = :cosmetic)
      Redis::RedisKeys::V2_PAGE_DRAFTS % {account_id: account_id,
                        template_id: id,
                        label: label,
                        user_id: User.current.id }
    end

    def set_defaults
      self.preferences = default_preferences
      self.account = self.portal.account
    end

    def clear_memcache_cache
      key = MemcacheKeys.multi_key(:portal_template, self.account_id, self.portal_id)
      MemcacheKeys.delete_from_cache key
    end

    def type_cache_key(type)
      "v2/PORTAL_TEMPLATE_PAGE:#{self.account_id}:#{self.id}:#{type}"
    end

  def api_v1_deprecation_redis_service
    @_api_v1_deprecation_redis_service ||= Portal::ApiV1Deprecation::LegacyRedis.new(template: self)
  end
end
