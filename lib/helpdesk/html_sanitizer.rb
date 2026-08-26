# frozen_string_literal: true
module Helpdesk
  module HtmlSanitizer
  REMOVE_CONTENTS = {remove_contents: %w[style title script math svg]}.deep_freeze
  
  def self.clean(html)
    return unless html
    begin
     Sanitize.fragment(html, Sanitize::CustomConfig::SANITIZE_VIDEO_CONTENT)
    rescue => e
      Sanitize.clean(html, Sanitize::CustomConfig::HTML_RELAXED)
    end
  end
  
  #Remove contents is the config which makes the sanitizer to remove the contents between the element tags, this config
  #will be merged with the default config of the sanitizer gem so that there will be no breakages in sanitizing
  def self.plain(html)
   plain_text(Sanitize.clean(html,REMOVE_CONTENTS)) if html
  end

  def self.sanitize_article(html)
    if html
      begin
        Sanitize.clean(html, Sanitize::CustomConfig::ARTICLE_WHITELIST) 
      rescue Exception => e
        Sanitize.clean(html, Sanitize::CustomConfig::HTML_RELAXED) 
      end
    end
  end

  def self.sanitize_post(html)
    if html
      begin
        Sanitize.clean(html, Sanitize::CustomConfig::POST_WHITELIST)
      rescue Exception => e
        Sanitize.clean(html, Sanitize::CustomConfig::HTML_RELAXED)
      end
    end
  end

  def self.sanitize_body(html)
    return unless html
    begin
      Sanitize.clean(html, Sanitize::CustomConfig::BODY_WHITELIST)
    rescue Exception
      Sanitize.clean(html, Sanitize::CustomConfig::HTML_RELAXED)
    end
  end

  # Identify encoded html entities and convert them to actual characters
  # For eg: &#x3c; should be converted to <
  def self.clean_html_entities(html)
    return html unless html.present? && html.is_a?(String)

    decimal_pattern = Regexp.new(/&#0*[0-9]{2,4};/)
    hexadecimal_pattern = Regexp.new(/&#[xX]0*[0-9a-fA-F]{2,4};/)
    predifined_pattern = Regexp.new(/&(lt|gt);/)
    html = CGI.unescapeHTML(html) if decimal_pattern.match?(html) || hexadecimal_pattern.match?(html) || predifined_pattern.match?(html)
    html
  end

  # Replace &amp; with & unless it is leading to formation of encoded html entities
  # For eg:
  # "A &amp; B" => "A & B"
  # "&amp;#x3c;div>" => "&amp;#x3c;div>"
  # "&amp;#x3c;div &amp; a>" => "&amp;#x3c;div & a>"
  def self.handle_amp_values(html)
    return html unless html.present? && html.is_a?(String)

    html.gsub(/&amp;(?!(#0*[0-9]{2,4});|#[xX]0*[0-9a-fA-F]{2,4};|(lt|gt);)/, '&')
  end

  def self.sanitize_hash(data)
    case data
    when String
      plain(data)
    when Hash
      data.transform_values { |value| sanitize_hash(value) }
    when Array
      data.map { |value| sanitize_hash(value) }
    else
      data
    end
  end

  private

    def self.plain_text(html)
      CGI::unescapeHTML(html)
    end
  end
end
