module Mobile::Actions::Solution::Folder

  PORTAL_ARTICLE_JSON = {
    published_primary_articles: {
      include: {
        attachments: {
          only: [:id, :content_content_type, :content_file_name, :content_file_size] 
        },
        cloud_files: { only: [:id, :url, :application_id, :filename] }
      }
    }
  }.freeze

  ARTICLE_JSON = {
      root: false,
      tailored_json: true,
      except: [:account_id, :import_id, :additional_data],
      include: {
        user: { only: [:id, :name], methods: :avatar_url },
        last_modified_user: { only: [:id, :name], methods: :avatar_url },
        attachments: { only: [:id, :content_content_type, :content_file_name, :content_file_size]}
      }
  }.freeze

  def to_mob_json(portal = false)
    if portal
      as_json(include: PORTAL_ARTICLE_JSON)
    else
      json = as_json
      json["folder"].merge!(mobile_articles_json)
      json
    end
  end

  def mobile_articles_json(json_format = nil)
    articles = visible_articles
    articles_json = articles.as_json(json_format || ARTICLE_JSON)
    { articles: articles_json }
  end

  def visible_articles
    articles = User.current.agent.assigned_solutions_permission ? self.articles.where(user_id: User.current.id) : self.articles
  end
end