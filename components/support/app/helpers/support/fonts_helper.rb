# frozen_string_literal: true

module Support::FontsHelper
  ALL_GOOGLE_FONTS_URL = 'https://fonts.googleapis.com/css?family=Open+Sans+Condensed:700|Source+Sans+Pro|Droid+Sans|Lato|Arvo|Droid+Serif|Oswald|Open+Sans|Merriweather|Roboto+Condensed|Roboto|Varela+Round';

  private

  FONT_FAMILIES = {
    v1: {
      'Source Sans Pro' => {
        'google_font_family' => 'Source+Sans+Pro:regular,italic,700,700italic',
        'fs_font_file_name' => 'source-sans-pro.css'
      },
      'Droid Sans' => {
        'google_font_family' => 'Droid+Sans:regular,700',
        'fs_font_file_name' => 'droid-sans.css'
      },
      'Lato' => {
        'google_font_family' => 'Lato:regular,italic,900,900italic',
        'fs_font_file_name' => 'lato.css'
      },
      'Arvo' => {
        'google_font_family' => 'Arvo:regular,italic,700,700italic',
        'fs_font_file_name' => 'arvo.css'
      },
      'Droid Serif' => {
        'google_font_family' => 'Droid+Serif:regular,italic,700,700italic',
        'fs_font_file_name' => 'droid-serif.css'
      },
      'Oswald' => {
        'google_font_family' => 'Oswald:regular,700',
        'fs_font_file_name' => 'oswald.css'
      },
      'Open Sans Condensed' => {
        'google_font_family' => 'Open+Sans+Condensed:300,300italic,700',
        'fs_font_file_name' => 'open-sans-condensed.css'
      },
      'Open Sans' => {
        'google_font_family' => 'Open+Sans:regular,italic,700,700italic&subset=latin,latin-ext',
        'fs_font_file_name' => 'open-sans.css'
      },
      'Merriweather' => {
        'google_font_family' => 'Merriweather:regular,700',
        'fs_font_file_name' => 'merriweather.css'
      },
      'Roboto Condensed' => {
        'google_font_family' => 'Roboto+Condensed:regular,italic,700,700italic',
        'fs_font_file_name' => 'roboto-condensed.css'
      },
      'Roboto' => {
        'google_font_family' => 'Roboto:regular,italic,700,700italic',
        'fs_font_file_name' => 'roboto.css'
      },
      'Varela Round' => {
        'google_font_family' => 'Varela+Round:regular',
        'fs_font_file_name' => 'varela-round.css'
      }
      # 'Helvetica Neue' => 'Helvetica+Neue:regular,italic,700,700italic'
    },
    v2: {
      'Source Sans Pro' => {
        'google_font_family' => 'Source+Sans+Pro:wght@400;600;700',
        'fs_font_file_name' => 'source-sans-pro.css'
      },
      'Droid Sans' => {
        'google_font_family' => 'Droid+Sans:wght@400;700',
        'fs_font_file_name' => 'droid-sans.css'
      },
      'Lato' => {
        'google_font_family' => 'Lato:wght@400;700;900',
        'fs_font_file_name' => 'lato.css'
      },
      'Arvo' => {
        'google_font_family' => 'Arvo:wght@400;700',
        'fs_font_file_name' => 'arvo.css'
      },
      'Droid Serif' => {
        'google_font_family' => 'Droid+Serif:wght@400;700',
        'fs_font_file_name' => 'droid-serif.css'
      },
      'Oswald' => {
        'google_font_family' => 'Oswald:wght@400;500;700',
        'fs_font_file_name' => 'oswald.css'
      },
      'Open Sans Condensed' => {
        'google_font_family' => 'Open+Sans+Condensed:wght@300;700',
        'fs_font_file_name' => 'open-sans-condensed.css'
      },
      'Open Sans' => {
        'google_font_family' => 'Open+Sans:wght@400;600;700',
        'fs_font_file_name' => 'open-sans.css'
      },
      'Merriweather' => {
        'google_font_family' => 'Merriweather:wght@400;700;900',
        'fs_font_file_name' => 'merriweather.css'
      },
      'Roboto Condensed' => {
        'google_font_family' => 'Roboto+Condensed:wght@400;700',
        'fs_font_file_name' => 'roboto-condensed.css'
      },
      'Roboto' => {
        'google_font_family' => 'Roboto:wght@400;500;700',
        'fs_font_file_name' => 'roboto.css'
      },
      'Varela Round' => {
        'google_font_family' => 'Varela+Round',
        'fs_font_file_name' => 'varela-round.css'
      }
    }
  }.deep_freeze

  GOOGLE_FONT_URL = {
    v1: -> (font_families) { "https://fonts.googleapis.com/css?family=#{font_families.join("|")}" },
    v2: -> (font_families) { "https://fonts.googleapis.com/css2?family=#{font_families.join("&family=")}&display=swap" },
  }.deep_freeze

  SELF_HOSTED_FONT_URL = {
    v1: -> (font) { "https://assets.freshservice.com/portal-fonts/css/v1-#{FONT_FAMILIES[:v1][font]['fs_font_file_name']}" },
    v2: -> (font) { "https://assets.freshservice.com/portal-fonts/css/v2-#{FONT_FAMILIES[:v2][font]['fs_font_file_name']}" }
  }

  def portal_fonts
    self_host_font? ? self_hosted_font_links : google_hosted_font_links
  end

  def self_host_font?
    # BaseRedis.key_exists?(Redis::RedisKeys::SELF_HOST_FONT) || BaseRedis.sismember?(Redis::RedisKeys::SELF_HOST_FONT_ACCOUNTS, current_account.id)
    BaseRedis.key_exists?(Redis::RedisKeys::SELF_HOST_FONT) && !BaseRedis.sismember?(Redis::RedisKeys::GOOGLE_FONT_ACCOUNTS, current_account.id)
  end

  def self_hosted_font_links
    unique_portal_fonts.each_with_object([]) do |font, output|
      output << "<link href='#{self_hosted_font_link(font)}' rel='stylesheet' type='text/css'>" if FONT_FAMILIES[current_account.portal_version][font]
    end.join('').html_safe
  end

  def self_hosted_font_link(font)
    SELF_HOSTED_FONT_URL[current_account.portal_version].call(font)
  end

  def unique_portal_fonts
    Portal::Template::FONT_PREFERENCES.map { |font| portal_customization.preferences[font] }.compact.uniq
  end

  def google_hosted_font_links
    include_google_font(unique_portal_fonts)
  end

  def include_google_font(fonts)
    font_families = fonts.map { |font| FONT_FAMILIES.dig(current_account.portal_version, font, 'google_font_family') }.compact
    font_link_tag(font_families) unless font_families.blank?
  end

  def font_link_tag(font_families)
    "<link href='#{google_font_url(font_families)}' rel='stylesheet' type='text/css'>".html_safe
  end

  def google_font_url(font_families)
    GOOGLE_FONT_URL[current_account.portal_version][font_families]
  end
end
