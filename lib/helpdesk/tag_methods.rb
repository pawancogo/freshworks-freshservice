module Helpdesk::TagMethods

  def create_tags(tag_list,item)
    tag_list = tag_list.split(',') if tag_list.is_a?(String)
    add_tag_list = tag_list.map { |tag| tag.strip }
    added_tags = add_ticket_tags(add_tag_list,item)
    {:tags_added => added_tags}
  end

  def update_tags(tag_list, remove_tags, item)
    tag_list = tag_list.split(',') if tag_list.is_a?(String)
    new_tag_list = tag_list.map { |tag| tag.strip }
    old_tag_list = item.tags.map(&:name)

    added_tags = add_ticket_tags(new_tag_list, item)
    #Choosing the ones that are not in the old list.
    new_tag_list.map!(&:downcase)
    removed_tags = remove_ticket_tags(old_tag_list.select {|tag| !new_tag_list.include?(tag.downcase) },item) if remove_tags
    #Choosing the ones that are in the old list and not in the new ones.

    # returning tag changes.
    result = {:tags_added => added_tags}
    result.merge!({:tags_removed => removed_tags}) if remove_tags
    result
  end

  def add_ticket_tags(tags_to_be_added, item)
    current_account ||= Account.current
    added_tags = []
    item_tag_names = item.tags.map{|tag| tag.name.downcase }
    tags_to_be_added = tags_to_be_added.select {|tag| item_tag_names.exclude? tag.downcase }
    return [] if tags_to_be_added.blank?
    existing_tags = current_account.tags.where(name: tags_to_be_added).group_by{|ele| ele.name.downcase}
    tags_to_be_added.each do |tag_string|
      if existing_tags.nil? || existing_tags[tag_string.downcase].nil?
        added_tags << (current_account.tags.find_by(name: tag_string) || current_account.tags.new(name: tag_string))
      else
        added_tags.concat(existing_tags[tag_string.downcase])
      end
    end
    added_tags.uniq!
    if item.new_record?
      item.tags = added_tags
    else
      item.tags += added_tags
    end
    added_tags.map(&:name)
  end

  def remove_ticket_tags(tags_to_be_removed,item)
    tags = item.tags.where(name: tags_to_be_removed)
    removed_tags = tags.map(&:name)
    unless tags.blank?
        tag_uses = item.tag_uses.tags_to_remove(item.id, tags.map{ |tag| tag.id }, "Helpdesk::Ticket")
        item.tag_uses.destroy tag_uses
        item.tags.reload
    end
    removed_tags
  end

  # Used by API v2
  def sanitize_tags(tags)
    Array.wrap(tags).map! { |x| RailsFullSanitizer.sanitize(x.to_s.strip) }.uniq(&:downcase).reject(&:blank?)
  end

  def construct_tags(tags_to_be_added)
    tag_list = []
    tags_to_be_added = sanitize_tags(tags_to_be_added)
    # add tags to the item which already exists
    # not using cache as the tags can be added more often. Hence using cache will result in full array. 
    existing_tags = Account.current.tags.where(:name => tags_to_be_added)
    tag_list.push(*existing_tags)
    # Collect new tags to be added
    existing_tag_names = tag_list.collect(&:name)
    tags_to_be_added.each do |tag|
      tag_list << Account.current.tags.new(:name => tag) unless existing_tag_names.any?{ |x| x.casecmp(tag).zero? }
    end
    tag_list
  end

end
