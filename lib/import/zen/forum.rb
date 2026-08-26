module Import::Zen::Forum
  include Import::CommonFunctions
  URL_REGEX = %r{^http(?:s)?\://}

 # class CategoryProp < Import::FdSax 
 #   element :name 
 #   element :description
 #   element :id , :as => :import_id
 # end
 
 class ForumProp < Import::FdSax
   element :name 
   element :description
   element "display-type-id" , :as => :forum_type
   element "visibility-restriction-id" , :as => :forum_visibility
   element "category-id" , :as => :category_id
   element :id , :as => :import_id  
 end

  class Attachment < Import::FdSax
    element :url
  end
  
 class Post < Import::FdSax 
   element :body
   element :id , :as => :import_id
   element "user-id" , :as => :user_id
   element "created-at" , :as => :created_at
   element "updated-at" , :as => :updated_at
   element "forum-id", :as => :forum_id
   element "entry-id", :as => :entry_id
   elements :attachment , :as => :attachments , :class => Attachment
 end

  class TopicProp < Import::FdSax
    element :title
    element :body
    element :id, as: :import_id
    element "forum-id", as: :forum_id
    element "submitter-id", as: :user_id
    element "created-at", as: :created_at
    element "updated-at", as: :updated_at
    element "flag-type-id", as: :stamp_type
    elements :post, as: :posts, class: Post
    elements :attachment, as: :attachments, class: Attachment
  end
 

 # As we have removed forum as part of rails 4, so remvoing category method to skip forum category creation
 # def save_category category_xml
 #    category_prop = CategoryProp.parse(category_xml)
 #    #category = @current_account.forum_categories.find(:first, :conditions =>['name=? or import_id=?',category_prop.name,category_prop.import_id])
 #    category  = @current_account.forum_categories.where('name = ? or import_id = ?',category_prop.name,category_prop.import_id).first
 #    unless category
 #      category = @current_account.forum_categories.create(category_prop.to_hash)
 #    else
 #      category.update_attribute(:import_id , category_prop.import_id )
 #    end
 # end

  def save_forum(forum_xml, workspace_name = '')
    @current_context = set_current_context(workspace_name)
    forum_prop = ForumProp.parse(forum_xml)
    return save_solution_folder(forum_prop) if solution_import?
  end

 # Removed forum_id for announcments object

 # we have planned not to create announcements as part of zendesk to freshservice import till there is any specific requirement
 # from customer.
  def save_entry(entry_xml, workspace_name = '')
    @current_context = set_current_context(workspace_name)
    BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'total_solutions')
    topic_prop = TopicProp.parse(entry_xml)
    return save_solution_article(topic_prop) if solution_import?
  end

# removing forum_id, as forum model is removed as part of rails 4 upgrade
# commenting out save_post method, as no announcement part is commented out
 def save_post post_xml
 end

  def save_solution_folder(forum_prop)
    category = @current_context.solution_categories.find_by(import_id: forum_prop.category_id)
    category = @current_context.solution_categories.find_or_create_by(name: "General") unless category
    # folder = category.folders.find(:first, :conditions =>['name=? or import_id=?',forum_prop.name,forum_prop.import_id])
    folder = category.folders.where('name = ? or import_id = ?', forum_prop.name, forum_prop.import_id).first
    unless folder
      folder_hash = forum_prop.to_hash.merge({ visibility: forum_prop.forum_visibility}).delete_if { |k, _v| [:forum_type, :forum_visibility].include?(k) }
      category.folders.create(folder_hash)
    else
      folder.update!(import_id: forum_prop.import_id)
    end
  end


  def save_solution_article(topic_prop)
    article = @current_context.solution_articles.find_by(import_id: topic_prop.import_id)
    unless article
      sol_folder = @current_context.folders.find_by(import_id: topic_prop.forum_id)
      user = @current_account.all_users.find_by(import_id: topic_prop.user_id)
      return unless user

      article_hash = topic_prop.to_hash.delete_if { |k, _v| [:body, :stamp_type, :forum_id].include?(k) }.merge({
                                                                                                  user_id: user.id,
                                                                                                  description: convert_inline_images(topic_prop.body),
                                                                                                  status: Solution::Article::STATUS_KEYS_BY_TOKEN[:published],
                                                                                                  art_type: Solution::Article::TYPE_KEYS_BY_TOKEN[:permanent]
                                                                                                  })
      article = sol_folder.articles.build(article_hash)
      article.account_id = @current_account.id
      article.workspace_id = @current_context.display_id
      article.save
      BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'completed_solutions')

      topic_prop.attachments.each do |attachment|
          # increment_key 'attachments_queued'
          BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'attachments_queued')
          SidekiqWorker.enqueue(Import::Zen::ZendeskAttachmentImport, {
                                                                        item_id: article.id,
                                                                        attachment_url: URI::DEFAULT_PARSER.escape(attachment.url),
                                                                        model: :article,
                                                                        account_id: @current_account.id,
                                                                        username: username,
                                                                        password: password,
                                                                        workspace_name: @current_context.name
                                                                      })
      end
    else
      article.update(import_id: topic_prop.import_id)
    end
  end

  def convert_inline_images  body
    return "-" if body.blank?
    desc_html = Nokogiri::HTML(CGI.unescapeHTML(body))
    desc_html.search('img').each do |img_tag|
      unless URL_REGEX.match img_tag['src']
        if img_tag['src'].start_with?("/attachments")
          image_url = "#{params[:zendesk][:url]}#{img_tag['src']}"
          begin
            file = RemoteFile.new(image_url, username, password)
            attachment = @current_account.attachments.build(
                                                          :content => file, 
                                                          :description => "public",
                                                          :attachable_type => "Image Upload", 
                                                          :account_id => @current_account.id
                                                          )
            attachment.save!
            img_tag['src'] = attachment.inline_url
          rescue => e
            puts "Attachment exceed the limit!"
            NewRelic::Agent.notice_error(e)
          end
        end
      end
    end
    desc_html.to_s
  end

end