# frozen_string_literal: true

class Portal::Version < ApplicationRecord
  include Redis::PortalRedis

  DEFAULT_PAGES = {
    user_login: 'public/hbs-templates/support_v2/pages/login.hbs',
    portal_home: 'public/hbs-templates/support_v2/v2.1/pages/home.hbs',
    ticket_list: 'public/hbs-templates/support_v2/pages/ticket_list.hbs',
    ticket_view: 'public/hbs-templates/support_v2/pages/ticket_show.hbs',
    user_signup: 'public/hbs-templates/support_v2/pages/signup.hbs',
    article_list: 'public/hbs-templates/support_v2/pages/articles_list.hbs',
    article_view: 'public/hbs-templates/support_v2/pages/article_view.hbs',
    search_layout: 'public/hbs-templates/support_v2/pages/search.hbs',
    search_result: 'public/hbs-templates/support_v2/pages/search_results.hbs',
    solution_home: 'public/hbs-templates/support_v2/pages/solutions_home.hbs',
    submit_ticket: 'public/hbs-templates/support_v2/pages/ticket_new.hbs',
    announcement_view: 'public/hbs-templates/support_v2/pages/announcement_detail.hbs',
    pending_approvals: 'public/hbs-templates/support_v2/pages/approval_list.hbs',
    solution_category: 'public/hbs-templates/support_v2/pages/solutions_folder_list.hbs',
    announcements_home: 'public/hbs-templates/support_v2/pages/announcements_list.hbs'
  }.transform_values { |filepath| File.read(filepath) }
  DEFAULT_LAYOUT = {
    header: 'public/hbs-templates/support_v2/v2.1/layout/header.hbs',
    footer: 'public/hbs-templates/support_v2/layout/footer.hbs',
    layout: 'public/hbs-templates/support_v2/layout/page_layout.hbs',
    head: 'app/views/layouts/support_v2/head.html'
  }.transform_values { |filepath| File.read(filepath) }

  DEFAULT_VERSION = {
    description: 'Default Version',
    title: 'Default',
    content: {
      pages: DEFAULT_PAGES,
      template: {
        preferences: Portal::Template::DEFAULT_PREFERENCES[:v2],
        custom_css: ''
      }.merge(DEFAULT_LAYOUT)
    }
  }.with_indifferent_access

  self.table_name = :portal_versions
  belongs_to_account
  belongs_to :portal
  belongs_to :published_by, class_name: 'User'
  belongs_to :user

  before_save :save_published_by

  class << self
    def default_version(portal)
      version = portal.versions.new(Portal::Version::DEFAULT_VERSION)
      version.updated_at = Time.current
      version
    end

    def as_blueprint(options = {})
      Portal::VersionsBlueprint.render_as_json(where(nil), options)
    end

    def reset_all_to_default(portal)
      return portal.versions.new(content: {}).draft! if(portal.try_it_out?)
      portal.versions.new.reset_to_default!
    end
  end

  def as_blueprint(options = {})
    Portal::VersionsBlueprint.render_as_json(self, options)
  end

  def current?
    portal.version_id == id
  end

  def portal_url
    portal.host
  end

  def content=(new_content = {})
    new_content = content.deep_merge(new_content)
    new_content[:translations] = sanitize_translations(new_content) if new_content[:translations]
    super(new_content)
  end

  # overriding for HashWithIndifferentAccess
  def content
    (self[:content] || {}).with_indifferent_access
  end

  def content_with_fallback
    @content_with_fallback ||= Portal::Version::DEFAULT_VERSION[:content].deep_merge(published_version_content).deep_merge(content)
  end

  def reset_to_default!
    self[:content] = {}
    save!
    make_current_version
  end

  def publish!
    self.updated_at = Time.current
    update_child_portal
    self.content = published_version_content.deep_merge(content)
    save! # self is draft
    make_current_version
  end

  def draft
    return @draft if defined?(@draft)
    cached_template = get_portal_redis_key(draft_key)
    @draft = Marshal.load(cached_template) rescue nil
  end

  def draft!
    draft_copy = dup
    draft_copy.updated_at = Time.current
    draft_copy.published_by_id = User.current.id
    set_portal_redis_key(draft_key, Marshal.dump(draft_copy))
    unset_memoized_variables
    portal.preview!
  end

  def discard_draft
    remove_portal_redis_key(draft_key)
    unset_memoized_variables
    portal.clear_preview!
  end

  def modified_pages
    content = draft.try(:content) || {}
    return [] if content['template'].blank? && content['pages'].blank?
    modified = (content['pages'] || {}).keys + (content['template'] || {}).keys
    modified = modified - ['preferences'] if content['template']['preferences'].blank?
    modified
  end

  [:header, :footer, :layout].each do |method_name|
    define_method("#{method_name}_with_published_fallback") do
      template_with_published_fallback[method_name]
    end
  end

  def content_with_published_fallback
    published_version_content.deep_merge(content)
  end

  def template_with_published_fallback
    self.class.optimized_custom_pages_enabled? ? (content_with_published_fallback[:template] || {}) : content_with_fallback[:template]
  end

  [:head, :header, :footer, :layout, :custom_css, :preferences].each do |method_name|
    define_method(method_name) do
      template[method_name]
    end
  end

  [:pages, :template, :translations].each do |method_name|
    define_method(method_name) do
      content_with_fallback[method_name]
    end
  end

  def self.optimized_custom_pages_enabled?
    BaseRedis.key_exists?(Redis::RedisKeys::OPTIMIZED_CUSTOM_PAGES)
  end

  def reset_pages(params:)
    Portal::Version::ResetPageToLastPublished.new(params: params, portal: portal).call
  end

  def portal_name
    portal_content[:name] || portal.portal_name
  end

  def logo_url
    if Account.current.mee_multiple_portals_erm? && !Account.current.features_included?(:multiple_portals)
      portal_content[:logo_url] || AssetHelper.cdn_url('logos/misc/logo.svg')
    else
      portal_content[:logo_url] || portal.logo_url || portal.logo_url_from_cache
    end
  end

  def linkback_url
    if Account.current.mee_multiple_portals_erm? && !Account.current.features_included?(:multiple_portals)
      portal_content[:linkback_url] || Rails.application.routes.url_helpers.support_home_path
    else
      portal_content[:linkback_url] || portal.preferences.with_indifferent_access.fetch(:logo_link, Rails.application.routes.url_helpers.support_home_path)
    end
  end

  def contact_info
    if Account.current.mee_multiple_portals_erm? && !Account.current.features_included?(:multiple_portals)
      portal_content[:contact_info]
    else
      portal_content[:contact_info] || portal.contact_info
    end
  end

  def published_version_content
    portal.current_version.try(:content) || {}
  end

  def draft_exists?
    BaseRedis.key_exists?(draft_key)
  end

  private

  def sanitize_translations(new_content)
    return {} if new_content[:translations].blank?
    translations = new_content[:translations].deep_dup
    deep_transform_values(translations) do |value|
      Helpdesk::HtmlSanitizer.sanitize_article(value)
    end
  end

  def deep_transform_values(hash, &block)
    hash.each do |key, value|
      if(value.is_a?(Hash))
        deep_transform_values(value, &block)
      else
        hash[key] = yield(value)
      end
    end
  end

  def make_current_version
    discard_draft
    unset_memoized_variables
    reload
    portal.version_id = id
    portal.save!
    portal.clear_preview!
  end

  def unset_memoized_variables
    remove_instance_variable(:@draft) if defined?(@draft)
    remove_instance_variable(:@content_with_fallback) if defined?(@content_with_fallback)
  end

  def save_published_by
    self.published_by_id = User.current.try(:id)
  end

  def page_by_token(token)
    pages[token]
  end

  def draft_key
    Redis::RedisKeys::PORTAL_VERSION_DRAFT % { account_id: account_id, user_id: User.current.id, portal_id: portal_id }
  end

  def portal_content
    published_version_content.deep_merge(content)[:portal] || {}
  end

  def update_child_portal
    return if Account.current.mee_multiple_portals_erm?

    # Cleanup below code during mee_multiple_portals_erm flag cleanup
    return if portal.main_portal || content[:portal].nil?
    Portal::ChildPortal.new(portal: portal, params: content[:portal]).update
    self.content = {portal: nil}
  end
end
