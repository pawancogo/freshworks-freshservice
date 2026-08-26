module AttachmentHelper
  def stub_attachment_virus_check
    allow_any_instance_of(Helpdesk::Attachment).to receive(:attachment_has_virus?).and_return(false)
    allow_any_instance_of(Itil::Attachment).to receive(:attachment_has_virus?).and_return(false)
  end

  def quick_create_post(params = {})
  	announcement = FactoryBot.create(:announcement)
  	test_post = FactoryBot.build(:post, :body => params[:body] || Faker::Lorem.sentence(word_count: 3),:user => announcement.user, :topic => announcement)
    test_post.account_id = @account.id
    test_post.save(validate: false)
    test_post
  end

  def build_fixture_attachment(fixture_path, namespace = :itil_attachments, options = {})
    file = fixture_file_upload(fixture_path, 'text/plain', :binary)
    attachment = @account.safe_send(namespace).build({content: file})
    attachment.content_file_size = Faker::Number.number(digits: 3)
    attachment.skip_virus_detection = true
    attachment.attachable_type = options[:attachable_type] if options[:attachable_type]
    attachment.attachable_id = options[:attachable_id] if options[:attachable_id]
    attachment.save
    attachment
  end

  def create_sample_attachment
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
     attachment = @account.attachments.build({
        :content => file,
      })
     attachment.description = "public"
     attachment.attachable_type = "Image Upload"
     attachment.save
     attachment
  end

  def create_private_sample_attachment
    file = fixture_file_upload('/image33kb.jpg', 'image/jpeg', :binary)
     attachment = @account.attachments.build({
        content: file,
      })
     attachment.description = "private"
     attachment.attachable_type = "Image Upload"
     attachment.save
     attachment
  end

  def create_sample_attachment_for_module_names_translation
    file_name = "./spec/fixtures/files/custom_translation/custom_translation.yml"
    custom_yml = Paperclip::StringioAdapter.new(StringIO.new(Psych.dump(module_names)))
    attachment_record = current_account.itil_attachments.custom_translations.new({
        content: custom_yml, content_file_name: file_name,
        description: 'en', attachable_id: current_account.id
      })
    attachment_record.save!
  end

  def create_sample_attachment_for_custom_fields_translation
    file_name = "./spec/fixtures/files/custom_translation/custom_translation.yml"
    custom_yml = Paperclip::StringioAdapter.new(StringIO.new(Psych.dump(sample_custom_fields)))
    attachment_record = current_account.itil_attachments.custom_translations.new({
        content: custom_yml, content_file_name: file_name,
        description: 'en', attachable_id: current_account.id
      })
    attachment_record.save!
  end

  def create_user_draft_attachment
      attachment = @account.attachments.build(
        content: ActionDispatch::Http::UploadedFile.new({
          filename: "image.gif".dup,
          tempfile: File.new("./spec/fixtures/files/image.gif")
        }),
        attachable_type: "UserDraft"
      )
      attachment.save
      attachment
  end

  def create_helpdesk_ticket_attachment(ticket_id)
    attachment = @account.attachments.build(
      content: ActionDispatch::Http::UploadedFile.new({
        filename: 'image.gif'.dup,
        tempfile: File.new('./spec/fixtures/files/image.gif')
      }),
      attachable_type: 'Helpdesk::Ticket',
      attachable_id: ticket_id
    )
    attachment.save
    attachment
  end

  def create_requested_item_attachment(req_item_id)
    attachment = @account.attachments.build(
      content: ActionDispatch::Http::UploadedFile.new({
        filename: 'image.gif'.dup,
        tempfile: File.new('./spec/fixtures/files/image.gif')
      }),
      attachable_type: 'Catalog::RequestedItem',
      attachable_id: req_item_id
    )
    attachment.save
    attachment
  end

  def sample_custom_fields
    {"custom_text": "Translated Custom Text", "custom_number": "Translated Custom Number", "custom_checkbox": "Translated Custom Checkbox", "custom_paragraph": "Translated Custom Paragraph", "custom_decimal": "Translated Custom Decimal", "custom_datetime": "Translated Custom Datetime", "custom_multiselect_dropdown": "Translated Custom Multiselect Dropdown", "custom_parent": "Translated Custom Parent", "custom_child": "Translated Custom Child", "Custom Dropdown": "Translated Custom Dropdown", "Get Smart": "Translated Get Smart", "Pursuit of Happiness": "Translated Pursuit of Happiness", "custom_lookup_field": "Translated Custom Lookup Field" }.stringify_keys
  end

  def module_names
    {"module_names" => {"Ticket": "", "Incident": "", "Service_Request": "Service Request Test", "Tickets": "Tickets Test", "Incidents": "Incidents Test", "Service_Requests": "Service Requests Test", "Problem": "Problem Test", "Problems": "Problems Test", "Change": "Change Test", "Changes": "Changes Test", "Release": "Release Test", "Releases": "Releases Test", "Asset": "Asset Test", "Configuration_Item": "Configuration Item Test", "CI": "CI Test", "Assets": "Assets Test", "Configuration_Items": "Configuration Items Test", "CIs": "CIs Test", "Contract": "Contract Test", "Contracts": "Contracts Test", "Solution": "Solution Test", "Solutions": "Solutions Test", "Announcement": "Announcement Test", "Announcements": "Announcements Test", "Service_Catalog": "Service Catalog Test", "Service_Category": "Service Category Test", "Service_Item": "Service Item Test", "Service_Catalogs": "Service Catalogs Test", "Service_Categories": "Service Categories Test", "Service_Items": "Service Items Test", "Agent": "Agent Test", "Agents": "Agents Test", "Requester": "Requester Test", "Requesters": "Requesters Test", "Department": "Department Test", "Departments": "Departments Test", "Role": "Role Test", "Roles": "Roles Test", "CAB": "CAB Test", "CABs": "CABs Test", "Change_Advisory_Board": "Change Advisory Board Test", "Change_Advisory_Boards": "Change Advisory Boards Test"}}.stringify_keys
  end

  def whitelist_attachment_extension(extensions)
    config = { whitelisted_attachment_extensions: extensions}
    Config.whitelisted_attachment_extensions = config
    Config.clear_cache_for(:whitelisted_attachment_extensions)
  end

  def clear_whitelist_attachment_extension
    Config.destroy_whitelisted_attachment_extensions!
    Config.clear_cache_for(:whitelisted_attachment_extensions)
  end

  def update_attachment_size(attachment, size = 20 * 1024 * 1024)
    attachment&.content_file_size = size
    attachment&.save
  end

  def create_ticket_note(test_ticket, file, private_note = false)
      ticket_note = create_note({source: test_ticket.source, ticket_id: test_ticket.id, body: Faker::Lorem.paragraph, user_id: @agent.id, private: private_note})
      ticket_note.attachments.build("content": file, "description": Faker::Lorem.characters(number: 10) , "account_id": ticket_note.account_id)
      ticket_note.save_note
      ticket_note
  end

  def build_attachment(options = {})
    attachable_type = options[:type] || 'UserDraft'
    attachment = @account.attachments.build(content: ActionDispatch::Http::UploadedFile.new({
                                                                                              filename: 'image.gif'.dup,
                                                                                              tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))
                                                                                            }), attachable_type: attachable_type)
    attachment.save
    attachment
  end

  def invalid_attachment_id
    Helpdesk::Attachment.last&.id.to_i + Faker::Number.number(digits: 3).to_i
  end

  def invalid_itil_attachment_id
    Itil::Attachment.last&.id.to_i + Faker::Number.number(digits: 3).to_i
  end

  def update_attachment_extension(attachment, filename)
    attachment&.content_file_name = filename.dup
    attachment&.save
  end

    def create_department
      test_department = FactoryBot.build(:itil_department, account_id: @account.id)
      test_department.save
      test_department.reload
      test_department
    end

    def create_shared_attachment
      test_ticket = create_ticket
      @test_note = create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 2)
      @attachment = @account.attachments.build({ content: fixture_file_upload('image33kb.jpg', 'image/jpg'), attachable_type: 'Account', attachable_id: 1})
      @attachment.save!
      @test_note.shared_attachments.build( attachment_id: @attachment.id)
      @test_note.save!
    end

    def create_test_ticket_and_note(department, file)
      user = add_new_user(@account, {department_head: true, department_users_attributes: {department_id: department.id } })
      test_ticket = create_ticket({ status: 2, attachments: {resource: file, description: Faker::Lorem.characters(number: 10)}, requester_id: user.id, department_id: department.id })
      ticket_note = create_ticket_note(test_ticket, file)
      ticket_note
    end

    def stub_privilege_methods
      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:department_head, nil, {options: {}}).and_return(false)
    end

    def assign_department_to_agent(test_department)
      @agent.departments = [test_department]
      @agent.save
    end

    def create_change_review(change)
      change_review = create_review({change_id: change.id})
      change_review.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                      description: Faker::Lorem.characters(number: 10),
                                      account_id: @account.id)
      change_review.save
      change_review
    end
end
