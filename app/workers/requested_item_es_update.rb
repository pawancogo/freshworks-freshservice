class RequestedItemEsUpdate < Search::SearchIndex

  def perform(args)
  	account = Account.current
  	drop_es_req_items(account) and return if args[:drop_all_req_items]
  	cond = ["catalog_requested_items.item_id = ?",args[:item_id]] if args[:item_id]
  	account.requested_catalog_items.active.where(cond).find_each do |req_item|
     	req_item.send_to_esv2_and_central
    end
  end

  private 
  
  def drop_es_req_items(account)
    SearchService::Client.new(account.id).remove_docs_of('requesteditem')
  end
end