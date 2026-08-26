# frozen_string_literal: true

module AssetLoader
  extend self

  # memoized in ApplicationHelper#asset_manifest
  def js_assets
    {
      app: js_app_assets(:app),
      plugins: js_app_assets(:plugins)
    }
  end

  # def css_assets
  #   {
  #     app: css_app_assets(:app),
  #     plugins: css_app_assets(:plugins)
  #   }
  # end

  # def ember_assets
  #   {
  #     js: ember_js_assets,
  #     css: ember_css_assets,
  #     json: ember_json_assets
  #   }
  # end

  # { vendor: "https://assets17.freshgenie.com/a/assets/vendor-cb2f73cf327dd206ca28defc3efffca6.js" }
  # { vendor: "http://localhost.freshservice-dev.com:3000/a/assets/vendor.js" }
  def ember_js_assets

    ember_files
    .select do |f|
      f =~ /#{ember_regex}\.js/
    end
    .each_with_object({}) do |f, hsh|
      # f:
      # staging/production - /data/freshservice/current/frontend/dist/assets/vendor-hash.js
      # dev - /itildesk/tmp/ember-cli/apps/frontend/assets/vendor.js

      # keys:
      # staging/production - ['assets', 'vendor-hash.js']
      # dev - ['assets', 'vendor.js']
      keys = f.split('/').reverse.take(2).reverse
      # k:
      # staging/production - ['assets', 'vendor-hash.js']
      # dev - ['assets', 'vendor.js']
      k = keys.last.split('-').first.split('.js').first.to_sym

      hsh[k] = "#{$ember_asset_URL}/#{keys.join('/')}"
    end
  end

  private

  # def ember_css_assets
  #   ember_files
  #   .select do |f|
  #     f =~ /#{ember_regex}\.css/
  #   end
  #   .map! do |f|
  #     "#{$ember_asset_URL}/#{f.split("/").last}"
  #   end
  # end

  # def ember_json_assets
  #   ember_files
  #   .select do |f|
  #     f =~ /#{ember_regex}\.json/
  #   end
  #   .map! do |f|
  #     "#{$ember_asset_URL}/#{f.split("/").last}"
  #   end
  # end

  def ember_files
    @ember_files ||= if EnvHelper.dev_or_test?
      Dir[Rails.root.join('tmp/ember-cli/apps/frontend/assets/*')]
    else
      # :nocov:
      Dir[Rails.root.join('frontend/dist/assets/*')]
      # :nocov:
    end
  end

  # for now, we only care about vendor files
  # /(freshservice|vendor)(\.rtl)?-\w+/.freeze
  def ember_regex
    @ember_regex ||= /(freshservice|vendor)(?:-\w+)?/.freeze
  end

  def js_manifests
    @js_manifests ||= {
      app: 'public/javascripts/cdn/app',
      plugins: 'public/javascripts/cdn/plugins'
    }
  end

  # def css_manifests
  #   @css_manifests ||= {
  #     app: 'public/src/cdn/app',
  #     plugins: 'public/src/cdn/plugins'
  #   }
  # end

  def js_app_assets(scope)
    Hash[asset_list(js_manifests[scope]).map do |asset|
      [asset.gsub('.js', '').to_s , digest_path("cdn/#{scope}/#{asset}")]
    end]
  end

  # def css_app_assets(scope)
  #   Hash[asset_list(css_manifests[scope]).map do |asset|
  #     [asset.gsub('.scss', '').to_s , digest_path("cdn/#{scope}/#{asset}")]
  #   end]
  # end

  def asset_list(path)
    Rails.application.assets.entries(path).map do |path_name|
      path_name if accept?(path_name)
    end.compact
  end

  def manifest
    return @manifest if defined?(@manifest)

    file = Rails.root.join('public/assets/manifest.json')
    @manifest = JSON.parse(File.read(file))['assets'] if File.exist?(file)
  end

  def digest_path(asset)
    manifest ? manifest[asset] : Rails.application.assets.find_asset(asset).digest_path
  end

  def accept?(filename)
    if filename.starts_with?('_')
      false
    elsif filename.ends_with?('js') || filename.ends_with?('scss') || filename.ends_with?('css')
      true
    else
      false
    end
  end
end
