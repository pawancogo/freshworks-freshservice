# frozen_string_literal: true
module DomainSearchHelper
  GLOBAL_DOMAINS = %w(euc au ind)

  def key
    @key ||= "^/(search_user_domain).*#{request.ip}"
  end

  def set_initial_value
    $rate_limit_store.set(key, '1:1599036042')
    $rate_limit_store.expire(key, 86400)
  end

  def subdomains
    GLOBAL_DOMAINS
  end

  def construct_query_params(email, global = 'true')
    { user_email: email, global: global }
  end

  def generate_digest(host)
    OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), host.chars.sort.join, '')
  end

  def frame_global_url(sub_domain, user_email)
    host = "#{sub_domain}-app.#{AppConfig['base_domain'][Rails.env]}"
    "https://#{host}/search_user_domain.json?user_email=#{user_email}&digest=#{generate_digest(host)}&global=false"
  end
end
