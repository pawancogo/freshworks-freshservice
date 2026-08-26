module Import::Csv::Solution

	include Import::Csv::CommonFunctions
	URL_REGEX = /^http(?:s)?\:\/\//

	def start_solution_import csv_row
		model_field.symbolize_keys!
		@csv_row = csv_row
		category = find_or_create_category
		folder = find_or_create_folder category if category
		if folder
			create_article(folder, category)
		else
			FsLogger.import("Solution Import Failed due to non creation of solution folder for category #{@csv_row.inspect} ")
		end
	end

	def find_or_create_category
		category_name = find_value(:category_name)
		unless category_name
			FsLogger.import("Solution Import Failed due to missing category name in the file")
			return 
		end
		
		category = @current_account.solution_categories.find_by(name: category_name)

    	category = @current_account.solution_categories.create(create_category_hash.merge!({:name => category_name})) unless category
  		
  		category

	end

	def create_category_hash
		{
			created_at: set_time(find_value(:category_created_at)),
			updated_at: set_time(find_value(:category_updated_at)),
			description: find_value(:category_description)
		}
	end

	def find_or_create_folder category
		folder_name = find_value(:folder_name)
		return unless folder_name

		folder = category.folders.find_by(name: folder_name)
      	folder = category.folders.create(create_folder_hash.merge!({:name => folder_name})) unless folder 
    	folder
	end


	def create_folder_hash
		{
			description: find_value(:folder_description),
			created_at: set_time(find_value(:folder_created_at)),
			updated_at: set_time(find_value(:folder_updated_at)),
			visibility: set_folder_visibility(find_value(:folder_visibility))
		}
	end

	def create_article(folder, category)
		article_id = find_value(:article_id)
		if article_id && @current_account.solution_articles.find_by(import_id: article_id)
			FsLogger.import("Solution Import Failed due to article already exists with id #{article_id}")
			return
		end

		user_email = find_value(:article_creator_email)
		user = @current_account.technicians.find_by(email: user_email)
		title = find_value(:article_title)
		description = find_value(:article_description)

		unless user_email and user and title and description
			FsLogger.import("Solution Import Failed due to missing user_email or user or solution article description or title for #{@csv_row.inspect} ")
			return
		end

		attachment_username, attachment_password = find_value(:attachment_username), find_value(:attachment_password)

	  article_hash = {
			user_id: user.id,
			title: title,
			description: convert_inline_images(description, attachment_username, attachment_password, title)
		}

	  article = folder.articles.build(create_article_hash.merge!(article_hash))
	  article.save
	  attachments = find_value(:attachments_url)
	  file_names = find_value(:file_names)
	  save_attachments(attachments, article, :article, file_names, attachment_username, attachment_password)
    BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'completed_solutions')
  end

  	def create_article_hash
  		{
  			status: set_article_type_or_status(find_value(:article_status)),
  			art_type: set_article_type_or_status(find_value(:article_type)),
  			updated_at: set_time(find_value(:article_updated_at)),
  			created_at: set_time(find_value(:article_created_at)),
  			import_id: find_value(:article_id),
  			account_id: @current_account.id
  		}
	end

	def set_article_type_or_status value
		#1=>Permanent,2=>Workaround for type
		#1=>draft,2=>published for status
		value = 1 unless ["1","2"].include? value
		value
	end

	def set_folder_visibility value
		#1=>all,2=>logged in users,3=>agents,4=>departments
		value = 3 unless ["1","2","3","4"].include? value
		value
	end


	def set_time time 
		Time.parse(time).utc.to_datetime rescue Time.now.utc.to_datetime
	end

	def convert_inline_images(body, attachment_username = nil, attachment_password = nil, title = 'article')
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
            file = RemoteFile.new(image_url, attachment_username, attachment_password, filename)
            attachment = @current_account.attachments.build(
                                                          :content => file, 
                                                          :description => "public",
                                                          :attachable_type => "Image Upload", 
                                                          :account_id => @current_account.id
                                                          )
            attachment.save!
            img_tag['src'] = attachment.inline_url
          rescue => e
            FsLogger.import("Inline Attachment import of #{title} failed due to #{e.message}")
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
