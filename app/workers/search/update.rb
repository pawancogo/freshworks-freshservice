module Search::Update

	class FolderArticles < Search::SearchIndex

	    def perform(args)
	      args.symbolize_keys!
	      folder = Account.current.folders.find(args[:folder_id])
	      folder_articles = folder.articles
	      es_update(folder_articles) unless folder_articles.blank?
	    end
  	end

end