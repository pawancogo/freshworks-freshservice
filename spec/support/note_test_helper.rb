# frozen_string_literal: true
module NoteTestHelper
  def create_note(params = {})
    test_note = FactoryBot.build(:helpdesk_note,
                         :source => params[:source] || Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"],
                         :notable_id => params[:ticket_id] || Helpdesk::Ticket.last.id,
                         :created_at => params[:created_at],
                         :user_id => params[:user_id] || @agent.id,
                         :account_id => @account.id,
                         :notable_type => 'Helpdesk::Ticket')
    test_note.incoming = params[:incoming] if params[:incoming]
    test_note.private = params[:private] if params[:private]
    test_note.category = params[:category] if params[:category]
    test_note.deleted = params[:deleted] if params[:deleted]
    body = params[:body] || Faker::Lorem.paragraph
    test_note.build_note_body(:body => body, :body_html => params[:body_html] || body)
    if params[:attachments]
      params[:attachments].each do |attach|
        test_note.attachments.build(:content => attach[:resource], 
                                      :description => attach[:description], 
                                      :account_id => test_note.account_id)
      end
    end
    test_note.save_note
    test_note
  end

  def create_broadcast_note(params={})
    broadcast_params = {:private => true,
     :category => Helpdesk::Note::CATEGORIES[:broadcast]
    }.merge(params)
    create_note broadcast_params
  end

  def broadcast_note_params(options={})
    params = options.merge(:private => true, :category => Helpdesk::Note::CATEGORIES[:broadcast])
    note_params params
  end

  def note_params(params={})
    params_hash = {:helpdesk_note => { 
                                      :note_body_attributes => { :body_html => params[:body] || Faker::Lorem.paragraph}, 
                                      :source => params[:source] || Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"],
                                      :category => params[:category],
                                      :private => params[:private],
                                     },
                    :ticket_id => params[:ticket_id] || Helpdesk::Ticket.first.id,
                  }
  end

  def create_note_with_attachments(params = {})
    file = File.new(Rails.root.join("spec/fixtures/files/attachment.txt"))
    attachments = [{:resource => file}]
    create_note(params.merge({:attachments => attachments}))
  end

  def api_note_pattern(note, options = {})
    {}.tap do |result|
      result[:id] = note.id
      result[:body] = note.body_html
      result[:body_text] = note.body
      result[:user_id] = note.user_id
      result[:notify_emails] = note.to_emails
      result[:created_at] = note.created_at
      result[:updated_at] = note.updated_at
      if Current.private_api?
        result[:attachments] = Array
        result[:cloud_files] = Array
        result[:user] = user_pattern(note.user) if options[:include]&.include?('user')
        result[:private] = note.private if note.notable_type.eql?('Itil::Change')
      end
    end
  end

  def user_pattern(user)
    {}.tap do |result|
      result[:email] = user.email
      result[:id] = user.id
      result[:mobile] = user.mobile
      result[:name] = user.name
      result[:phone] = user.phone
      result[:job_title] = user.job_title
      result[:avatar_url] = user.avatar_url
      result[:vip_user] = user.vip_user
      result[:is_agent] = user.agent?
      result[:location_id] = user.location_id
      result[:deleted] = user.deleted
      result[:active] = user.active
      result[:deactivated] = user.deactivated_user?
    end
  end

  def notes_pattern(notes: [], options: {}, has_next: false)
    results = {}
    results[:notes] = notes.map do |note|
      api_note_pattern(note, options)
    end
    results[:meta] = { has_next: has_next } if Current.private_api?
    results
  end
end
