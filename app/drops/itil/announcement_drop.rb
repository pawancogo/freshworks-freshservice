# encoding: utf-8
class Itil::AnnouncementDrop < BaseDrop
  
  include Rails.application.routes.url_helpers
  
  self.liquid_attributes += [:title, :posts_count]

  def initialize(source)
    super source
  end

  def user
  	source.user
  end

  def created_on
    source.created_at
  end

  def has_comments
  	(source.posts_count > 1) ? true : false
  end

  def first_post
    source.posts.published.first
  end
  
  def last_post
  	source.last_post
  end

  def id
    source.id
  end

  def url
  	send("#{namespace}_announcement_path", source)
  end

  def planned_start_date
    source.planned_start_date
  end

  def planned_end_date
    source.planned_end_date
  end

end