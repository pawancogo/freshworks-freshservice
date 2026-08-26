# frozen_string_literal: true
module LiquidTemplateSafeRenderer
  def render_placeholders_with_fallback(data, placeholder_hash)
    begin
      Liquid::Template.parse(data).render(placeholder_hash)
    rescue => e
      Rails.logger.info("Error while parsing placeholders: #{e.message}")
      placeholders = data.scan(/\{\{(\w+)\}\}/).flatten.uniq
      placeholders.each do |placeholder|
         rendered_placeholder = Liquid::Template.parse("{{#{placeholder}}}").render(placeholder_hash)
         data = data.gsub("{{#{placeholder}}}", rendered_placeholder)
       end
      data
    end
  end
end
