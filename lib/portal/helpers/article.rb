module Portal::Helpers::Article

	def article_attachments article
		output = []

		if(article.attachments.size > 0 or article.cloud_files.size > 0)
			output << %(<div class="attachments-wrap clearfix">
          			<div class="attachment-info-wrapper">
					<span><strong>#{pluralize(article.attachments.size + article.cloud_files.size, t('attachment'), t('attachments'))}</strong></span>)
			output << %(<span class="attachment-tooltip" data-placement="right" title="#{t('helpdesk.tickets.attachments_virus_scan_info')}"><i style="color:#999" class="icon-info"></i></span>)
			output << %(</div>)
			output << %(<div class="cs-g-c attachments" id="article-#{ article.id }-attachments">)

			article.attachments.each do |a|
				output << attachment_item(a.to_liquid)
			end
			(article.cloud_files || []).each do |c|
				output << cloud_file_item(c.to_liquid)
			end

			output << %(</div></div>)
		end

		output.join('').html_safe
	end

	def article_list folder, limit = 5, reject_article = nil
		if(folder.present? && folder['articles_count'] > 0)
			articles = folder['articles']
			articles.reject!{|a| a['id'] == reject_article['id']} if(reject_article != nil)
				output = []
			output << %(<ul>#{ articles.take(limit).map { |a| article_list_item a.to_liquid }.join() }</ul>)
			if articles.size > limit
				output << %(<a href="#{folder['url']}" class="see-more">)
				output << %(#{ I18n.t('portal.article.see_all_articles', :count => folder['articles_count']) })
				output << %(</a>)
			end
			output.join("")
		end
	end

	def link_to_see_all_articles folder
		label = I18n.t('portal.article.see_all_articles', :count => folder['articles_count'])
		link_to label, folder['url'], :title => label, :class => "see-more"
	end

	def related_articles_list article, limit = 5
		output = []
		output << %(<ul>#{ article.related_articles.take(limit).map { |a| article_list_item(a.to_liquid) }.join() }</ul>)
		output.join("")
	end

	def suggested_articles_list token
		list = ""
		articles = @context.registers[:action_view].assigns['jwt_hash'][:article]
		articles.each do |article|
			article.deep_symbolize_keys!
			list << "<li data-id='#{article[:id]}'><p><a href='/support/solutions/articles/#{article[:id]}?jwt=#{token}&id=#{article[:id]}'>#{truncate(article[:title], 35)}</a></p><p>#{truncate(Helpdesk::HtmlSanitizer.sanitize_article(article[:desc_un_html]), 120)}</p></li>"
		end
		return list
	end

	def suggested_articles article, container='suggested_articles'
		if render_for_ml?
			output = []
			output << %(<div id=#{container}>)
			output << %(<section class="article-list">)
			output << %(<h3 class="list-lead">#{I18n.t('ml.suggested_articles')}</h3>)
			output << %(<ul id="suggested-article-list">#{suggested_articles_list(@context.registers[:action_view].params[:jwt])}</ul>)
			output << %(</section></div>)
			output.join("")
		end
	end

	def related_articles article, limit=10, container='related_articles'
		output = []
		output << %(<div id="#{container}">)
		output << %(<div class="cs-g-c">)
		output << %(<section class="article-list">)
		output << %(<h3 class="list-lead">#{I18n.t('portal.article.related_articles')}</h3>)
		output << %(<ul rel="remote" 
			data-remote-url="/support/search/articles/#{article.id}/related_articles?container=#{container}&limit=#{limit}" 
			id="related-article-list"></ul>)
		output << %(</section></div></div>)
		output.join("")	
	end

	def more_articles_in_folder folder
		%( <h3 class="list-lead">
			#{I18n.t('portal.article.more_articles', :article_name => folder['name'])}
		</h3>)
	end

	def article_list_item article
		output = <<-HTML
			<li>
				<div class="ellipsis">
					<a target="#{article.target}" href="#{article.url}">#{h(article['title'])}</a>
				</div>
			</li>
		HTML
		output.html_safe
	end

	def render_for_ml?
		@token = @context.registers[:action_view].params[:jwt]
		return false unless @token
		current_user = User.current
		@decoded_sas_token = @token && decode_token_for_ml
		sas_ticket = @decoded_sas_token && Account.current.tickets.unresolved.find_by(display_id: @decoded_sas_token['ticket_id'])
		@is_requester = sas_ticket && current_user && sas_ticket.requester_id.eql?(current_user.id) ? true : false
		Account.current.email_bot_enabled? && sas_ticket
	end

	def article_voting article
		if !article.voted_by_user? || render_for_ml?
			output = []
			output << %(<p class="article-vote #{'sas_voting_container' if render_for_ml?}" 
							id="voting-container" 
							data-user-id="#{User.current.id if User.current}" 
							data-article-id="#{article.id}">)
			output << %(<span class="default_message">#{render_for_ml? ? I18n.t('ml.feedback.feedback_text', :ticket_id => @decoded_sas_token['ticket_id']) : t('feedback.title')}</span>)
			output << article_voting_up(article)
			output << article_voting_down(article)
			output << %(</p>)
			output << article_feedback
			return output.join('').html_safe
		end
	end

	def article_voting_up(article)
		output = []
		output << %(<span data-href="#{article.thumbs_up_url}#{'?jwt='.concat(@token) if render_for_ml?}" class="vote-up a-link btn btn-primary" id="article_thumbs_up" 
					data-remote="true" data-method="put" data-update="#voting-container" 
					data-user-id="#{User.current.id if User.current}"
					data-article-id="#{article.id}"
					data-update-with-message="#{render_for_ml? ? @is_requester ? I18n.t('ml.feedback.thumbs_up_res', :ticket_id => @decoded_sas_token['ticket_id']) : t('solution.articles.article_useful') : t('feedback.up_vote_thank_you_message')}">
					#{render_for_ml? ? @is_requester ? t('ml.feedback.thumbs_up_btn') : t('ml.feedback.thumbs_up_btn_non_req') : t('feedback.upvote')})				
		output << %(</span>)
		output.join('').html_safe
	end

	def article_voting_down(article)
		output = []
		output << %(<span data-href="#{article.feedback_url}#{'?jwt='.concat(@token) if render_for_ml?}" class="vote-down a-link btn btn-secondary" id="article_thumbs_down"
					data-remote="true" data-method="get" data-update="#vote-feedback-form"
					data-user-id="#{User.current.id if User.current}"
					data-article-id="#{article.id}"
					data-hide-dom="#voting-container" data-show-dom="#vote-feedback-container">
					#{render_for_ml? ? t('ml.feedback.thumbs_down_btn') : t('feedback.downvote')})
		output << %(</span>)
		output.join('').html_safe
	end

	def article_feedback
		output = []
		output << %(<div class="hide #{'sas_voting_container' if render_for_ml?}" id="vote-feedback-container">)
		output << %(	<div class="lead">#{render_for_ml? ? I18n.t('ml.feedback.thumbs_down_text', :ticket_id => @decoded_sas_token['ticket_id']) : t('feedback.downvote_feedback_messasge')}</div>)
		output << %(	<div id="vote-feedback-form">)
		output << %(		<div class="sloading loading-small loading-block"></div>)
		output << %(	</div>)
		output << %(</div>)
		output.join('').html_safe
	end

  private

  def decode_token_for_ml
    begin
      JWT.decode(@token.delete(' '), Helpdesk::SECRET_2)[0]
    rescue JWT::VerificationError
      token = JWT.decode(@token.delete(' '), Helpdesk::OLD_SECRET_2)[0]
      Rails.logger.info("[OLD_SECRET_USED] Old Secret used for JWT decode for ML")
      token
    rescue
      nil
    end
  end
end