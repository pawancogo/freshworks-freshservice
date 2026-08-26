module CspHelper
  CSP_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'csp_urls.yml'))
  DYNAMIC_SCRIPT_SRC = {
    survey: ->() { 'https://cdn.surveyserv.com/widget.min.js' unless Rails.env.development? },
    support: ->() { Freshservice::Support.url }
  }

  def csp_policies
    reset_policies if BaseRedis.get_value_from_hash_key(Itil::RedisKeys::CSP_URLS, 'reset')
    @@csp_policy ||= construct_csp_policy
  end

  def csp_report_only_mode?
    Account.current.try(:mee_csp_revamp_enabled?) ? Csp::Generator.new(request: request).csp_report_only_mode? : (csp_enabled? && csp_report_only? && web_request?)
  end

  def csp_enabled?
      BaseRedis.sismember?(Redis::RedisKeys::CONTENT_SECURITY_POLICY, Account.current.try(:id))
  end

  def reset_policies
    @@csp_policy = nil
  end

  def csp_report_only?
    MemoizeUntil.hour(:csp_report_only) {
      BaseRedis.get_key(Redis::RedisKeys::CONTENT_SECURITY_POLICY_REPORT_ONLY)
    }
  end

  def userpilot_tracking_enabled?
    ::BaseRedis.get_key(::Redis::RedisKeys::USER_PILOT_ANALYTICS_ENABLED).present? || Rails.env.staging?
  end


  private
    def construct_csp_policy
      base_domain = AppConfig['base_domain'][Rails.env]
      assets_domain = AppConfig['csp'][Rails.env]['assets_domain']
      mkapp_domain = AppConfig['csp'][Rails.env]['mkapp_domain']
      @@src_urls = BaseRedis.get_full_hash(Itil::RedisKeys::CSP_URLS)

      csp_val = "default-src 'self' #{base_domain}; "
      csp_val << script_src
      csp_val << connect_src
      csp_val << "font-src #{constant_urls('font-src')} #{assets_url} #{mkapp_domain} #{AppConfig[:freshchat][:host]} #{staging_userpilot_font_src_urls}; "
      csp_val << "form-action #{constant_urls('form-action')} #{assets_domain} #{base_domain}; "
      csp_val << frame_ancestors
      csp_val << "frame-src #{constant_urls('frame-src')} #{Freshservice::Support.url} #{assets_domain} #{base_domain} #{subscription_currencies_url.join(' ')} #{FRESHVISUALS_CONFIG["base_url"]} #{FRESHRELEASE_CONFIG[:reports_url]} #{freshcaller_csp_url} #{AppConfig[:freshchat][:host]} *.#{FRESHRELEASE_CONFIG[:base_domain]} *.#{Rails.env.production? ? 'freshchat' : 'freshpori'}.com #{current_account.organisation_domain}; "
      csp_val << img_src
      csp_val << manifest_csp_src
      csp_val << "media-src #{constant_urls('media-src')} #{base_domain} #{staging_userpilot_media_src_urls}; "
      csp_val << "object-src #{constant_urls('object-src')}; "
      csp_val << "child-src #{constant_urls('child-src')} #{base_domain}; "
      csp_val << style_src(base_domain, mkapp_domain)
      csp_val
    end

  def script_src
    # Add dynamic urls to DYNAMIC_SCRIPT_SRC
    current_freshchat_url = Rails.env.production? ? 'freshchat' : 'freshpori'
    "script-src #{constant_urls('script-src')} #{FreshcallerConfig['asset_url']} #{MarketplaceConfig::FRESHPARENT_URL} #{MarketplaceConfig::MKP_VIEWER_URL} #{assets_url} #{AppConfig[:freshchat][:host]} #{AppConfig[:freshchat][:js_link]} #{IrisNotificationsConfig['socketioUrl']} #{IrisNotificationsConfig['rtsUrl']} #{IrisNotificationsConfig['irisUrl']} *.#{current_freshchat_url}.com/js/agent-widget.js *.#{current_freshchat_url}.com/js/widget.js *.#{current_freshchat_url}.com/js/co-browsing.js #{Helpdesk::ASSET_URL[:"#{Rails.env}"][:http]} #{Helpdesk::ASSET_URL[:"#{Rails.env}"][:https]} #{OmnibarConfig["scriptUrl"]} #{FRESHRELEASE_CONFIG[:synergy_url]} #{dynamic_script_src_urls} #{staging_userpilot_script_src_urls} #{tinymce_cloud_csp_urls}; "
  end

  def frame_ancestors
    "frame-ancestors #{constant_urls('frame-ancestors')}; "
  end

  def connect_src
    socket_autorefresh_host_new = NodeConfig['socket_autorefresh_host_new']
    socket_host = NodeConfig['socket_host']
    iris_notification_url = IrisNotificationsConfig['host']
    ember_asset_url = $ember_asset_host_url_https.join(' ')
    react_asset_url = $react_asset_host_url_https.join(' ')
    vue_asset_url = $vue_asset_host_url_https.join(' ')
    "connect-src #{constant_urls('connect-src')}#{' http://localhost.freshservice-dev.com:4000/api/' if Rails.env.development?} #{AppConfig[:freshchat][:host]} wss://#{socket_autorefresh_host_new} #{ConvUiConfig['bot_url']} wss://#{socket_host} #{CollabConfig['collab_url']} #{CollabConfig['rts_url']} #{socket_autorefresh_host_new} #{iris_notification_url} #{socket_host} #{ember_asset_url} #{react_asset_url} #{vue_asset_url} #{CollabConfig['rts_url'].sub('https', 'wss')} #{FreshpipeServiceConfig[:central_v2][:url].sub('/collector', '')} #{staging_userpilot_connect_src_urls} #{tinymce_cloud_csp_urls}; "
  end

  def img_src
    itldesk_bucket = S3_CONFIG[:itil_bucket]
    s3_bucket = S3_CONFIG[:bucket]
    "img-src blob: data: #{constant_urls('img-src')} s3.amazonaws.com/#{itldesk_bucket}/ s3.amazonaws.com/#{s3_bucket}/ #{assets_url} #{img_inline_url} *#{CLOUD_FRONT_CONFIG[:attachments_domain]}/data/helpdesk/attachments/#{Rails.env}/ #{current_account.organisation_domain} #{staging_userpilot_img_src_urls}; "
  end

  def manifest_csp_src
    "manifest-src #{constant_urls('manifest-src')}; "
  end

  def assets_url
    urls = $asset_sync_https_url + $ember_asset_host_url_https + $react_asset_host_url_https + $vue_asset_host_url_https
    urls.join(" ")
  end

  def constant_urls(src)
    "#{CSP_CONFIG[src].join(' ')} #{@@src_urls[src]}".strip
  end

  def img_inline_url
    "#{AppConfig[:attachment][Rails.env][:protocol]}://#{AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']]}#{AppConfig[:attachment][Rails.env][:port]}/inline/attachment"
  end

  def freshcaller_csp_url
    " *.#{FreshcallerConfig['base_domain']}" if FreshcallerConfig['base_domain'].present?
  end

  def subscription_currencies_url
    Subscription::Currency.select("billing_site").map do |domain|
      "https://#{domain.billing_site}.chargebee.com"
    end
  end

    def web_request?
      request.cookies["_itildesk_session"]
    end

    def dynamic_script_src_urls
      DYNAMIC_SCRIPT_SRC.values.map(&:call).join(' ')
    end

    def style_src(base_domain, mkapp_domain)
      "style-src #{constant_urls('style-src')} #{AppConfig[:freshchat][:host]} #{mkapp_domain} #{base_domain} #{assets_url} *.#{Rails.env.production? ? 'freshchat' : 'freshpori'}.com/css/agent-widget.css *.#{Rails.env.production? ? 'freshchat' : 'freshpori'}.com/css/widget.css #{OmnibarConfig["stylesUrl"]};"
    end

    def staging_userpilot_connect_src_urls
      return '' unless userpilot_tracking_enabled?
      [
        'https://uploads.userpilot.io',
        'https://api.userpilot.io',
        'wss://api.userpilot.io',
        'https://find.userpilot.io',
        'https://find-x.userpilot.io',
        'https://find-y.userpilot.io',
        'https://find-z.userpilot.io',
        'https://find-w.userpilot.io',
        'wss://analytex.userpilot.io',
        'wss://analytex-us.userpilot.io',
        'wss://analytex-eu.userpilot.io',
        'wss://analytex-in.userpilot.io',
        'https://analytex.userpilot.io',
        'https://analytex-us.userpilot.io',
        'https://analytex-eu.userpilot.io',
        'https://analytex-in.userpilot.io',
        'https://reporting.userpilot.io',
        'wss://reporting.userpilot.io',
        'https://playground.userpilot.io'
      ].join(' ')
    end

    def staging_userpilot_font_src_urls
      return '' unless userpilot_tracking_enabled?
      [
        'https://fonts.googleapis.com',
        'https://fonts.gstatic.com',
        'https://fonts.userpilot.io'
      ].join(' ')
    end

    def staging_userpilot_media_src_urls
      return '' unless userpilot_tracking_enabled?
      'https://js.userpilot.io'
    end

    def staging_userpilot_img_src_urls
      return '' unless userpilot_tracking_enabled?
      [
        'https://media.userpilot.io',
        'https://uploads.userpilot.io',
        'https://gifs.userpilot.io',
        'https://videos.userpilot.io'
      ].join(' ')
    end

    def staging_userpilot_script_src_urls
      return '' unless userpilot_tracking_enabled?
      [
        'https://userpilotsdk.freshservice.com',
        'https://js.userpilot.io',
        'https://deploy.userpilot.io'
      ].join(' ')
    end

    # TinyMCE Cloud CDN host. Only emitted when BOTH conditions are met:
    #   1. The account has the `emb_modern_text_editor` temp feature enabled
    #      (i.e. it's actually on the TinyMCE-based rich-text editor), AND
    #   2. The `TINYMCE_EDITOR_HOSTING_MODE` Redis key is set to `"cloud"`
    #      (same signal consumed by the frontend to flip the editor bundle
    #      from our self-hosted CDN to Tiny Cloud).
    #
    # Any other state (flag off, Redis key missing / empty / "self-hosted" /
    # any other value) leaves the CSP untouched so we never widen the policy
    # for accounts that aren't actively loading from cdn.tiny.cloud.
    #
    # Injected into both `script-src` (tinymce.min.js + themes/models/icons/
    # officially-supported language packs/premium plugins/licensekeymanager)
    # and `connect-src` (API-key validation pings + chunk-manifest fetches).
    def tinymce_cloud_csp_urls
      return '' unless tinymce_cloud_hosting_enabled?
      'https://cdn.tiny.cloud'
    end

    def tinymce_cloud_hosting_enabled?
      return false unless current_account&.emb_modern_text_editor?
      BaseRedis.get_key(Itil::RedisKeys::TINYMCE_EDITOR_HOSTING_MODE).eql?('cloud')
    end
end
