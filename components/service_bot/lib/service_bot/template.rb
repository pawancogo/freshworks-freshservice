# frozen_string_literal: true
# rubocop:disable Layout/TrailingWhitespace, Style/ClassAndModuleChildren, Layout/IndentationWidth, Rails/FilePath
class ServiceBot::Template
  def initialize(template: )
    @template = template
  end

  def call
    return unless @template
    answer_bot_templates[@template] || card_view
  end

  private
  
  def answer_bot_templates
   YAML::load_file(File.join(Rails.root, "components", "service_bot", "config", "service_bot", "msteam_templates.yml")).symbolize_keys
  end

  def card_view
    JSON.parse(File.read("components/service_bot/config/service_bot/templates/#{@template}.json"))
  end
end
