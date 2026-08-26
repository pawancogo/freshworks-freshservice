module Import::Freshdesk::Solutions

 include Import::Freshservice::ItilMethods

 URL_REGEX = /^http(?:s)?\:\/\//



  #because of freshdesk exported a wrong solution.xml (dummy folder was added inside a articles section)
  #below DummyFolder class was added as a temp fix. will revert back once freshdesk rectifies that.
  class DummyFolder < Import::FdSax
   element "id", :as => :dummy_id
  end

  class Attachment < Import::FdSax
    element "attachment_url", :as => :url
    element "content-file-name", :as => :filename
  end

  class SolutionArticle < Import::FdSax

    element "art-type", :as => :art_type
    element "created-at", :as => :created_at
    element "desc-un-html", :as => :desc_un_html
    element :description
    element "folder-id", :as => :folder_id 
    element :id, :as => :import_id
    element :status
    element "thumbs-down", :as => :thumbs_down
    element "thumbs-up", :as => :thumbs_up
    element :title
    element "updated-at", :as => :updated_at
    element "user-id", :as => :user_id
    element "workspace-id", as: :workspace_id
    elements "folder", :as => :dummy_folder, :class => DummyFolder
    elements "helpdesk-attachment", :as => :attachments , :class => Attachment
    elements "attachment", :as => :attachments , :class => Attachment
  end


  class SolutionFolder < Import::FdSax

    element "category-id", :as => :category_id
    element "created-at", :as => :created_at
    element :description
    element :id, :as => :import_id
    element "is-default", :as => :is_default
    element :name
    element "updated-at", :as => :updated_at
    element :visibility
    element "workspace-id", as: :workspace_id
    elements "solution-article", :as => :solution_articles, :class => SolutionArticle
    elements "article", :as => :solution_articles, :class => SolutionArticle

  end


  class SolutionCategory < Import::FdSax 

    element "created-at" , :as => :created_at
    element :description
    element :id , :as => :import_id
    element :name
    element "updated-at" , :as => :updated_at
    element "workspace-id", as: :workspace_id
    elements "solution-folder", :as => :solution_folders, :class => SolutionFolder
  end
   



def save_solution_folder(solution_xml, alternate_user = nil)
  solution_prop = SolutionCategory.parse(solution_xml)
  category = @current_context.solution_categories.where('name = ? or import_id = ?', solution_prop.name, solution_prop.import_id).first
  
  unless category
    category_hash = solution_prop.to_hash
    category = @current_context.solution_categories.create(category_hash)
  else
    category.update_attribute(:import_id, solution_prop.import_id) if category.import_id != solution_prop.import_id.to_i
  end
  
  solution_prop.solution_folders.each do |solution_folder|
    folder = category.folders.where('name=? or import_id=?',solution_folder.name,solution_folder.import_id).first
    
    unless folder
      folder_hash = solution_folder.to_hash
      folder = category.folders.create(folder_hash)
    else
      folder.update_attribute(:import_id , solution_folder.import_id ) if folder.import_id != solution_folder.import_id.to_i
    end  

    solution_folder.solution_articles.each do |solution_article|
      save_solution_article(solution_article, alternate_user, folder)
    end
  end
end


def save_solution_article(topic_prop, alternate_user, sol_folder)
  article = @current_context.solution_articles.find_by(import_id: topic_prop.import_id)
  if article
     FsLogger.import("Solution Article with import id #{topic_prop.import_id} skipped as it already exists ")
     return
  end

  user = @current_account.users.find_by(import_id: topic_prop.user_id) || alternate_user
  unless user
    FsLogger.import("Solution Article Import Failed due to missing user with id #{topic_prop.user_id} for article with id #{topic_prop.import_id}")
    return 
  end
  topic_prop.created_at = Time.parse(topic_prop.created_at).utc
  topic_prop.updated_at = Time.parse(topic_prop.updated_at).utc
  article_hash = topic_prop.to_hash.merge({:user_id =>user.id,
                                          :description => convert_inline_images(topic_prop.description)})
  article = sol_folder.articles.build(article_hash)
  article.account_id = @current_account.id 
  article.thumbs_down = topic_prop.thumbs_down.to_i
  article.thumbs_up = topic_prop.thumbs_up.to_i
  
  article.status = Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft] if fs_esm_enabled?(source) && @current_context.try(:draft?)
  begin
   article.save!
  rescue => e
    if e.message.include?('The specified user cannot own this article')
      FsLogger.import("Solution article (#{article.title}) skipped since the user (#{user.email}) can't own it without permissions - #{user.can_view_all_solutions?}")
      return
    end
    FsLogger.import("Solution Article Import Failed for article with id #{topic_prop.import_id} due to #{e.message}")
    return
  end
  topic_prop.attachments.each do |attachment_prop|
     save_attachments attachment_prop.url,attachment_prop.filename,:article,article.id
  end
end

def convert_inline_images  body
    return "-" if body.blank?
  
    code = (body.match /pre(.*)\/pre/m)

    if code.present?
      
        original = code.captures[0]
        replacement = code.captures[0]
    
        replacement.gsub! "&lt;" , '*^'
        replacement.gsub! "&gt;" , '^*'

        body.gsub! Regexp.new(Regexp.escape(original)), replacement
      

    end

    desc_html = Nokogiri::HTML(CGI.unescapeHTML(body))
    desc_html.search('img').each do |img_tag|
      if URL_REGEX.match img_tag['src']
          image_url = "#{img_tag['src']}"
          begin
            filename = File.basename(URI.parse(image_url).path)
            file = RemoteFile.new(image_url,nil,nil,filename)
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
    desc = desc_html.to_s
    if code.present?
      desc.gsub! '*^','&lt;'
      desc.gsub! '^*','&gt;'
    end

    desc
  end

end