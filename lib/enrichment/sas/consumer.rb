class Enrichment::Sas::Consumer < Enrichment::AbstractConsumer

  def type
    :ML
  end

  # def is_enabled?(current_account_id=0)
  #   current_account_id = Account.current.id unless Account.current.nil?
  #   (defined?(@sas_enabled) ? @sas_enabled : @sas_enabled = BaseRedis.key_exists?(Redis::RedisKeys.key(:sas_enabled, current_account_id)))
  #   @sas_enabled = true
  # end

  class PostEnricher
    def enrich(response, args = {})
      sas_details = []
      
      current_account = Account.current
      workspace_id = args[:ticket].workspace_id
      user = Account.current.users.find(args[:ticket].requester_id)
      current_portal = current_account.portals.find_by(id: response[:result][:portal_id])
      portal_url = (current_portal && !current_portal.portal_url.blank?) ? current_portal.portal_url : current_account.host
      url_protocol = current_portal ? current_portal.url_protocol : current_account.url_protocol
      visible_article_ids = visible_article_ids_for(workspace_id, user)
      response[:result][:data].each do |article_detail|
        next unless visible_article_ids.include?(article_detail[:id].to_i)
        begin
          article_detail = article_detail.with_indifferent_access
          article_detail[:title] = article_detail[:title].slice(0,70)
          article_detail[:detail] = Helpdesk::HtmlSanitizer.sanitize_article(article_detail[:detail])
          article_detail[:detail] =  article_detail[:detail].slice(0,150)
          article_detail[:url] = Rails.application.routes.url_helpers.support_solutions_article_url(article_detail[:id], 
              :host => portal_url, :protocol => url_protocol)
          sas_details.push([article_detail[:id],article_detail[:title],article_detail[:detail],article_detail[:url]])
          
        rescue Exception => e
          Rails.logger.error "Error while fetching solution article suggestions \n#{e.message}\n#{e.backtrace.join("\n\t")}"
          return nil
        end
      end
      sas_details
    
    end
    def visible_article_ids_for(workspace_id, user)
       Account.current.solution_articles.visible_to(user).where(workspace_id: workspace_id).ids
    end
  end
  
end