module AccountsHelper 
	LANGUAGES_LIMIT = 5
	def breadcrumbs
		_output = []
		_output << "<i class='ficon-arrow-left-0'></i>"
		_output << pjax_link_to(t('admin.home.index.back_to_rebranding'), edit_account_path)
		_output << "/ #{t('accounts.multilingual_support.manage_languages')}"
		"<div class='manage_languages_breadcrumb breadcrumb'>#{_output.map{ |bc| "<li>#{bc}</li>" }.join(" ")}</div>".html_safe
	end
  
  	def portal_languages_objects
    	@portal_languages_objects ||= (@account.account_additional_settings_from_cache.supported_languages || []).map { |l| Language.by_code(l) }.sort_by(&:name).map(&:name)
  	end 

	def languages_listing lang_list
		content = ""
		if lang_list.length == LANGUAGES_LIMIT + 1
			content << lang_list.join(', ')
		else
			content << lang_list.first(LANGUAGES_LIMIT).join(', ')
			content << more_languages(lang_list[LANGUAGES_LIMIT..-1]) if lang_list.size > LANGUAGES_LIMIT
		end
	  content.html_safe
	end

	def more_languages lang_list
		%{
      	<span
      	class="tooltip"
      	data-html="true"
      	title="#{populate_language_list(lang_list)}">
     		#{I18n.t('itil.email_notifications.more_languages', :count => lang_list.size)}</span>
	    }
	end

  def populate_language_list lang_list
    lang_list.collect { |lang| "<div class='text-left'>#{h(lang)}</div>" }.join.html_safe
  end

  
end
