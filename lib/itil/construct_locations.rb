# frozen_string_literal: false
module Itil::ConstructLocations
  def get_location_options(selected = nil, block_level = false)
    construct_location_view(location_tree(current_account.cmdb_locations.arrange(order: :name)), 0, block_level, selected).html_safe
  end

  def construct_location_view(arg, padding = 0, block_level = false, selected)
    selected = selected.is_a?(Integer) ? [selected] : selected.map { |v| v.to_i } if selected
    parent = ''
    arg.each do |key|
      parent << "<option class='level#{padding} "
      if block_level && (key[:metadata][:level] >= 4)
        parent << "select2-disabled'"
      elsif selected && selected.include?(key[:metadata][:id])
        parent << "' selected='selected' "
      else
        parent << "'"
      end
      parent << "value='#{key[:metadata][:id]}'> " + key[:data]
      parent << '</option>'
      parent << construct_location_view(key[:children], padding + 1, block_level, selected)
    end
    parent
  end

  def add_link(location, add_new_link, href = '')
    href << "<div class='links-container'>"
    href << "<a class='add-link ficon-add-new tooltip' onclick='fnAddlink(event, this, #{location.id})' data-original-title='#{I18n.t('cmdb.ci_type.add')}'></a>" if(location.depth < 4 && add_new_link)
    href << "<a class='edit-link ficon-edit tooltip' onclick='editLink(event,#{location.id})' data-original-title='#{I18n.t('cmdb.ci_type.edit')}'></a>"
    href << "<a class='delete-link ficon-delete tooltip' onclick='fnDeletelink(event, this, #{location.id})' data-original-title='#{I18n.t('cmdb.ci_type.delete')}'></a>"
    href << '</div>'
    href
  end

  def location_tree(hash_arg, add_new_link = false, array_arg = [])
    hash_arg.each do |key, val|
      this_node = {
        data: "#{key.name}" + ( add_link(key, add_new_link) if add_new_link ).to_s,
        # :data =>  (add_new_link ? key.name+add_link(key,add_new_link) : key.name),
        metadata: { id: key.id,
                       level: key.depth,
                       name: key.name },
        children: location_tree(val, add_new_link)
      }
      array_arg << this_node
    end
    array_arg
  end
end
