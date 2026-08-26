# frozen_string_literal: true
class Portal::ApiV1Deprecation::LegacyRedis
  def initialize(template: )
    @template = template
  end

  def update_api_v1_redis
    return unless Account.current.api_v1_deprecated_pc_feature?
    handle_template
    handle_pages
  rescue StandardError => error
    Rails.logger.info( "Error when checking API v1 deprecation : #{error.message}")
    return
  end

  def reset_api_v1_redis
    BaseRedis.remove_key(api_v1_redis_key) if Account.current.api_v1_deprecated_pc_feature?
  rescue StandardError => error
    Rails.logger.info( "Error when checking API v1 deprecation : #{error.message}")
    return
  end

  private

  def contains_v1?(content_to_check)
    (content_to_check || '').split("\n").any? { |line| Portal::API_V1_DEPRECATION_REGEX.match?(line) }
  end

  def add_or_remove_redis_for_page(page)
    contains_v1?(page.content) ? add_api_v1_redis_key(page.page_type) : remove_api_v1_redis_key(page.page_type)
  end

  def add_or_remove_redis_for_template(template_item)
    contains_v1?(@template.public_send(template_item)) ? add_api_v1_redis_key(template_item) : remove_api_v1_redis_key(template_item)
  end

  def handle_template
    [:header, :footer, :layout, :head].each { |template_item| add_or_remove_redis_for_template(template_item) }
  end

  def handle_pages
    @template.pages.each { |page| add_or_remove_redis_for_page(page) }
  end

  def api_v1_redis_key
    Redis::RedisKeys::API_V1_PORTAL_SECTIONS_LIST % { account_id: Account.current.id, portal_id:  @template.portal_id }
  end

  def remove_api_v1_redis_key(value)
    BaseRedis.srem(api_v1_redis_key, value.to_s)
  end

  def add_api_v1_redis_key(value)
    BaseRedis.sadd(api_v1_redis_key, value.to_s)
  end
end
