module WebhookConcern

	def ticket_params
	    params_hash = { 
	    				source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
	                	subject: generate_title,
	                	created_at: @options[:created_at],
	                	ticket_body_attributes: { description_html: "", description: "" } 
	                }
	    params_hash = params_hash.merge(requester_id: @contact.present? ? @contact.id : current_account.system_user_from_cache.id)
	    params_hash
  end

  def note_params
  		user_id = @agent.present? ? @agent.id : current_user.id
	    {
	      user_id: user_id,
	      private: true,
	      source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
	      note_body_attributes: { body_html: call_notes.gsub("\n","<br>") }
	    }
	end

  def generate_title
	  I18n.t("admin.freshcaller.ticket.#{@options[:status]}_description", customer: customer_title, agent: agent_details)
	end
  	
	def generate_description mod='ticket'
    placeholder = @options[:status] ? @options[:status] : @options[:payload_type]
   	I18n.t("admin.freshcaller.#{mod}.#{placeholder}_description",customer: customer_title, agent: agent_details) 
	end

	def call_notes
  	I18n.t('admin.freshcaller.note_html', call_note: @options[:note] ? @options[:note] : " -") 
	end

	def agent_details 
    return "#{@agent.name}(#{@options[:number] || @options[:agent_number]})" if @agent.present?
    @options[:number] || @options[:agent_number]
	end

  def customer_title
    if @contact.present?
        return ( @contact.name.in?([@contact.phone, @contact.mobile]) ? @contact.name : 
                                        "#{@contact.name} (#{@options[:customer_number] || @options[:caller][:number]})" )
    end
    @options[:customer_number] || @options[:caller][:number] 
  end

	def incoming_missed_call?
  	incoming? && @options[:status].eql?('abandoned')
  end

  def incoming_voicemail?
  	incoming? && @options[:status].eql?('voicemail_inprogress')
  end

  def incoming?
  	@options[:direction].eql?('incoming')
  end

  def ticket_call?
	  @item.local_integratable_type.eql?('Helpdesk::Ticket')
	end

  def fetch_contact_with_number
		load_contact_from_search || load_contact_from_db
	end

  def load_contact_from_search
    @options[:customer_number] ? search_with_or_without_cc(@options[:customer_number],@options[:country_code])
              : search_with_or_without_cc(@options[:caller][:number],@options[:caller][:country_code])
  end

  #num --> "+919436287436", cc --> "+91", In with cc case, excluding special chars("+")
  def search_with_or_without_cc num, cc
    res = search_user(num.gsub(/[^\d]/,'')) 
    return res if res.present? || cc.blank?
    search_user(num.sub(cc,''))
  end

	def search_user(contact_no)
      begin
        records = Search::V2::QueryHandler.new({
          account_id:   current_account.id,
          context:      :requester_autocomplete,
          exact_match:  :true,
          types:        ['user'],
          es_models:    { 'user' => { model: 'User', associations: [] } },
          es_params:    {:account_id=>current_account.id, :search_term => contact_no }
        }).query_results
        return records.first if records.length > 0
    	rescue e
        Rails.logger.error "Searchv2 exception in contact search - #{e.message} - #{e.backtrace.first}"
        NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Searchv2 exception in contact search"}})
    	end
  end

  def load_contact_from_db
    number = @options[:customer_number] || @options[:caller][:number]

    run_on_replica { current_account.users.find_by('phone = ? OR mobile = ?', number, number) }
	end

end
