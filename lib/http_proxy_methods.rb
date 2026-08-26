module HttpProxyMethods

  include MemcacheKeys

  def replace_placeholders(domain, rest_url, user_current)
    SAFE_URLS.each do |item|
      domain_pattern = Regexp.new "^https?:\/\/#{item[:domain]}$"
      if(domain_pattern.match domain)
        item[:placeholders].each do |placeholder, m|
          rest_url = rest_url.gsub(placeholder, send(m, rest_url))
        end
      end
    end
    rest_url
  end
  SAFE_URLS = []

  def remove_sensitive_data(data)
    data.except(:password, :custom_auth_header)
  end

  def decrypt(password)
    return 'X' if password.empty? # Password shouldn't be empty for API keys
    private_key = OpenSSL::PKey::RSA.new(File.read('config/cert/private.pem'), 'freshserviceprivate')
    private_old_key = OpenSSL::PKey::RSA.new(File.read('config/cert/private_old.pem'), 'freshprivate')
    begin
      private_key.private_decrypt(Base64.decode64(password))
    rescue
      private_old_key.private_decrypt(Base64.decode64(password))
    end
  end

  def encrypt(data)
    public_key = OpenSSL::PKey::RSA.new(File.read("config/cert/public.pem"))
    Base64.encode64(public_key.public_encrypt(data))
  end

  def fetch_nested_hash(hash, array, value)
    parsed =
      begin
        JSON.parse(value)
      rescue JSON::ParserError, TypeError
        value
      end

    resolved_value =
      if parsed.is_a?(Array)
        parsed.to_json
      else
        parsed
      end

    hash.dig(*array[0..-2])[array.fetch(-1)] = resolved_value
    hash
  end

  def construct_render_hash(test_params)
    render_hash = {}
    render_hash.default_proc = -> (h, k) { h[k] = Hash.new(&h.default_proc) }
    test_params.each do |key, value|
      check_placeholder = key.scan(/{{(.*?)}}/)
      next if check_placeholder.blank?
      keys_array = check_placeholder.flatten.first.split('.')
      (keys_array.length == 1) ? render_hash[keys_array.first] = value : fetch_nested_hash(render_hash, keys_array, value)
    end
    render_hash
  end
end
