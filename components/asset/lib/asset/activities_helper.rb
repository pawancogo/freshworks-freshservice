# frozen_string_literal: true
module Asset::ActivitiesHelper
  private

  def sanitize_data(data, is_content)
    return sanitize_activities(data) if is_content
    data.each_with_object([]) do |sub_content, sub_contents|
      sub_contents << (sub_content.is_a?(Array) ? sanitize_activities(sub_content.join(', ')) : sanitize_activities(sub_content))
    end unless data.nil?
  end

  def sanitize_activities(data)
    private_api? ? Helpdesk::HtmlSanitizer.clean(data) : RailsFullSanitizer.sanitize(data)
  end
end
