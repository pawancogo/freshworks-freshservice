class Helpdesk::KbaseArticles
  extend Helpdesk::Utils::Attachment

  class << self

  def create_article_from_email(article_params)
    account = Account.fetch_by_id(article_params[:account])
    user = account.users.find_by(id: article_params[:user])
    if user.nil?
      Rails.logger.tagged(:EMAIL_PROCESSING_FAILURE) { Rails.logger.info("Unable to create article as user is deleted or deactivated") }
      return
    end
    if user.agent? or from_support_email?(user, account)
      article = add_knowledge_base_article(account, user, article_params[:title], article_params[:description]) 
      process_or_create_attachment(article_params, article, account)
    end
  end

  def from_support_email?(user, account)
    account.email_configs.select{ |x| x.reply_email == user.email }.present?
  end

  def process_or_create_attachment(article_params, article, account)
    attachments = []
    content_ids = article_params[:content_ids] 
    temp_body_html = String.new(article.description) if content_ids.present?
    article_params[:attachments].each_pair do |key,value|
      begin
        next if value.nil?
        content_id = content_ids[key]
        inline = temp_body_html && temp_body_html.include?("cid:#{content_id}")
        if article_params[:x_attachment_api_enabled]
          att = Helpdesk::Attachment.create_attachment_from_email_params(account, article, value, inline)
          attachments.push att unless inline
        else
          att = create_article_attachments(article, account, value, content_id, inline, key)
        end
        temp_body_html.sub!("cid:#{content_id}", att.inline_url) if inline
      rescue Helpdesk::Utils::Attachment::ExtensionError => ex
        Rails.logger.error("ERROR ::: #{ex.message}")
        next
      rescue HelpdeskExceptions::AttachmentLimitException => ex
        Rails.logger.error("ERROR ::: #{ex.message}")
        break
      rescue => e
        Rails.logger.error("Error while processing attachments :#{e.message}")
        break
      end
    end
    if content_ids.present? || attachments.present?
      article.description = temp_body_html unless content_ids.blank?
      article.attachments = attachments unless attachments.blank?
      article.save!
    end
  end

  def create_article_attachments(article, account, value, content_id, inline, key)
    attachment = {
      :content => value, 
      :account_id => account.id, 
      :description => content_id.present? ? 'content_id' : ''
    }
    attachment = create_attachment(inline ? account : article, attachment, key, inline)
    attachment.save
    attachment
  end

  def create_attachment(parent, created_attachment, name, inline)
    if inline
      created_attachment.merge!({:attachable_type => "Image Upload"})
      parent.attachments.build(created_attachment)
    else
      create_attachment_from_params(parent, created_attachment, nil, name)
    end
  end

  def create_article_from_note(account, user, title, description, attachments)
    article = add_knowledge_base_article(account, user, title, description)        

    (attachments || []).each do |attachment|
      attachment = Account.current.attachments.find(attachment) unless attachment.is_a?(Hash)
      next unless attachment.present?
      article.attachments.create(content: attachment[:resource] || attachment.resource, account_id: article.account_id)
    end
  end

  def add_knowledge_base_article(account, user, title, description)

    default_category = account.solution_categories.find_by(is_default: true)
    default_folder = default_category.folders.find_by(is_default: true) if default_category

    if default_folder
      article = default_folder.articles.build(
        :title => title,
        :description => description,
        :status => Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
        :art_type => Solution::Article::TYPE_KEYS_BY_TOKEN[:permanent]
      )
      article.user = user
      article.account = account
      article.workspace_id = default_folder.workspace_id
      article.save
      article
    end
  end

  end
end