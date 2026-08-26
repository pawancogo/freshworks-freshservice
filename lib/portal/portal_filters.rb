module Portal::PortalFilters
	include ActionView::Helpers::TagHelper
	include ActionView::Helpers::DateHelper
	include ActionView::Helpers::UrlHelper
	
	# ActionView::Base.default_form_builder = FormBuilders::RedactorBuilder
	
	# Have to move these into their respective pages
	def bold content
		content_tag :strong, content
	end
	
	# Ticket info for list view
	def default_info ticket
		output = []
		unless ticket.requester.nil? or User.current.eql?(ticket.requester)
			output << %(#{I18n.t('ticket.portal_created_on', :username => h(ticket.requester.name), :date => ticket.created_on)})
		else
			output << %(#{I18n.t('ticket.portal_created_on_same_user', :date => ticket.created_on)})
		end

		output << %(#{I18n.t('ticket.assigned_agent')}: <span class='emphasize'> #{ticket.agent.name}</span>) unless ticket.agent.blank?
		
		output.join(" ").html_safe
	end

	# Pageination filter for generating the pagination links
	def default_pagination(paginate, previous_label = "&laquo; #{I18n.t('previous')}", next_label = "#{I18n.t('next')} &raquo;")
	    html = []
	    if paginate['parts'].size > 0
		    html << %(<div class="pagination"><ul>)
		    if paginate['previous']
		    	html << %(<li class="prev">#{link_to(previous_label.html_safe, paginate['previous']['url'])}</li>)
		    else
		    	html << %(<li class="prev disabled"><a>#{previous_label}</a></li>)
		    end

		    for part in paginate['parts']
		      if part['is_link']
		        html << %(<li>#{link_to(part['title'], part['url'])}</li>)        
		      elsif part['title'].to_i == paginate['current_page'].to_i
		        html << %(<li class="disabled gap"><a>#{part['title']}</a></li>)        
		      else
		        html << %(<li class="active"><a>#{part['title']}</a></li>)
		      end	      
		    end

		    if paginate['next']
		    	html << %(<li class="next">#{link_to(next_label.html_safe, paginate['next']['url'])}</li>)
		    else
		    	html << %(<li class="next disabled"><a>#{next_label}</a></li>)
		   	end

		    html << %(</ul></div>)
		end		
	    html.join(' ').html_safe
	end

	def windowed_links
      prev = nil

      visible_page_numbers(0, 100).inject [] do |links, n|
        # detect gaps:
        links << %(<a>&hellip;</a>) if prev and n > prev + 1
        links << %(<a>#{n}</a>)
        prev = n
        links
      end
    end

	def visible_page_numbers current_page, total_pages
	    inner_window, outer_window = 4, 1
	    window_from = current_page - inner_window
	    window_to = current_page + inner_window
	    
	    # adjust lower or upper limit if other is out of bounds
	    if window_to > total_pages
	      window_from -= window_to - total_pages
	      window_to = total_pages
	    end
	    if window_from < 1
	      window_to += 1 - window_from
	      window_from = 1
	      window_to = total_pages if window_to > total_pages
	    end
	    
	    visible   = (1..total_pages).to_a
	    left_gap  = (2 + outer_window)...window_from
	    right_gap = (window_to + 1)...(total_pages - outer_window)
	    visible  -= left_gap.to_a  if left_gap.last - left_gap.first > 1
	    visible  -= right_gap.to_a if right_gap.last - right_gap.first > 1

	    visible    
	  end

	# Applicaiton link helpers
	# !PORTALCSS move this area INTO link_helpers later
	def login_via_google label
		link_to(label, "/google/login", :class => "icon-google-signin") if Account.current.features_included? :google_signin
	end

	# Ticket specific filters
	def brief ticket
		_output = []
		unless ticket.requester.nil? or User.current.eql?(ticket.requester)
			_output << %( #{I18n.t('ticket.portal_created_on',
								:username => ticket['requester']['name'], 
								:date => ticket['created_on']
							)} )
		else
			_output << %( #{I18n.t('ticket.portal_created_on_same_user', :date => ticket['created_on'])} )
		end
		unless ticket['freshness'] == :new
			_output << %( "#{I18n.t('ticket.assigned_agent')}: <span class='emphasize'> #{ ticket['agent']['name'] } </span>" )
		end
		_output.join(" ").html_safe
	end
end
