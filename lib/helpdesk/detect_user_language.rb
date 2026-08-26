class Helpdesk::DetectUserLanguage
  URL = '/api/v1/detect/lang'.freeze
  THRESHOLD = 0.5
  LANGUAGE_MAPPING = {
    ja: 'ja-JP',
    nb: 'nb-NO',
    pt: 'pt-PT',
    ru: 'ru-RU',
    sv: 'sv-SE',
    zh: 'zh-CN',
    no: 'nb-NO',
    cy: 'cy-GB',
    lv: 'lv-LV'
  }

  def self.set_user_language!(user, text, uuid)
    uuid ||= SecureRandom.uuid
    user.language = user.account.language
    begin
      result = nil
      body = generate_body(user, text, uuid)
      http_proxy = HttpRequestProxy.new
      params = build_request_params(fetch_configs(:host_name), URL, body)
      OpenTelemetry.tracer_provider.tracer.in_span("Custom/Language/user_language_detection") do
        result = http_proxy.fetch_using_req_params(params, { auth_header: fetch_configs(:auth_code) })
      end
      prediction = handle_result(result)
      if prediction['confidence'] > THRESHOLD
        language = custom_mapping(prediction['language'])
        user.language = language if I18n.available_locales_with_name.map { |_, sym| sym.to_s }.include? language
      end
    rescue Exception => e
      Rails.logger.error "#{uuid} Error while trying to retrieve user languague for user - #{user.id}, account - #{user.account.id}. Error -  #{e}"
      NewRelic::Agent.notice_error(e, { custom_params: { description: "Error occurred while detecting user language using Freshdesk - request_id : #{uuid}"}})
    end
    user.save
  end

  private

  def self.custom_mapping(language)
    LANGUAGE_MAPPING.key?(language.to_sym) ? LANGUAGE_MAPPING[language.to_sym] : language
  end

  def self.generate_body(user, text, req_id)
    {
      'username': user.account_id,
      'q': text,
      'request_id': req_id,
      'application_id': EMAIL_SERVICE_CONFIG[:application_id],
      'org_id': user.account.organisation_from_cache || ''
    }
  end

  def self.build_request_params(host_name, endpoint, body)
    {
      domain: host_name,
      rest_url: endpoint,
      method: 'post',
      ssl_enabled: 'true',
      content_type: 'application/json',
      body: body.to_json
    }
  end

  def self.fetch_configs(key)
    AppConfig["language_detection_service"][key]
  end

  def self.handle_result(result)
    raise 'Failure Code returned' if result && result[:status] != 200
    result = JSON.parse(result[:text])
    result = result['data']
    raise 'Invalid data format' if result.nil?
    detections = result['detections']
    raise 'Invalid data format' if detections.nil? || detections[0].size != 1
    detections[0][0]
  end
end
