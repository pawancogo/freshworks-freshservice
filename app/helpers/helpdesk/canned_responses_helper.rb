module Helpdesk::CannedResponsesHelper
  
  def vizible_to_me?(ca_response)
    vizible = true
    if privilege?(:manage_canned_responses)
      vizible = false  if ca_response.folder.personal? and !ca_response.visible_to_me?
    else
      if ca_response.folder.personal?
        vizible = false if !ca_response.visible_to_me?
      else
        vizible = false
      end
    end
    vizible
  end

  def get_editable_canned_responses(items)
    items.each_with_object([]) { |item, arr| arr << item.id if vizible_to_me?(item) }
  end
end
