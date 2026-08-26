class Solution::FolderDrop < BaseDrop
  
  include Rails.application.routes.url_helpers
  
  self.liquid_attributes += [:name , :description , :visibility]

  def context=(current_context)    
    current_context['paginate_url'] = support_solutions_folder_path(source)
    
    super
  end
  
  def initialize(source)
    super source
  end

  def name
    source.translated_name
  end

  def description
    source.translated_description
  end
  
  def id
    source.id
  end
  
  def url
    support_solutions_folder_path(source)
  end

  def category
    source.category
  end
  
  def articles_count
    @articles_count ||= @source.published_articles.count(:all)
  end
  
  def articles
    @articles ||= begin
      eager_load_tags? ? articles_without_tags.includes(:tags) : articles_without_tags.to_a
    end
  end

  private

  def eager_load_tags?
    # Refer https://freshworks.freshrelease.com/ws/FS/tasks/FS-201567
    BaseRedis.sismember?(Redis::RedisKeys::RETRIEVE_ARTICLES_WITH_TAGS, Account.current.id)
  end

  def articles_without_tags
    @source.published_articles.filter_records(@per_page, @page)
  end
end
