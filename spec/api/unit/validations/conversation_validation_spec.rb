require 'spec_helper'
RSpec.describe Ticket::ConversationValidation do
  before do
    @currrent_account_present = Account.current.present?
    Account.first.make_current unless Account.current
    @last_user_id = Account.current.all_users.last.id
  end
  after { Account.reset_current unless @currrent_account_present }
  it "numericality" do
    controller_params = { "user_id" => 1, :body => Faker::Lorem.paragraph }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:create)).to(eq(true))
  end
  it "invalid user id param 1" do
    controller_params = { :user_id => 0, :body => Faker::Lorem.paragraph }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:create)).to(eq(false))
  end
  it "invalid user id param 2" do
    item = Helpdesk::Note.new(:user_id => (@last_user_id + 1))
    item.build_note_body(:body => Faker::Lorem.paragraph)
    conversation = ConversationDelegator.new(item)
    expect(conversation.valid?(:create)).to(eq(false))
  end
  it "valid user id" do
    item = Helpdesk::Note.new(:user_id => (@last_user_id))
    item.build_note_body(:body => Faker::Lorem.paragraph)
    conversation = ConversationDelegator.new(item)
    expect(conversation.valid?(:create)).to(eq(true))
  end
  it "without user id" do
    item = Helpdesk::Note.new
    item.build_note_body(:body => Faker::Lorem.paragraph)
    conversation = ConversationDelegator.new(item)
    expect(conversation.valid?(:create)).to(eq(true))
  end
  it "valid user id param" do
    controller_params = { :user_id => (@last_user_id), :body => Faker::Lorem.paragraph }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:create)).to(eq(true))
  end
  it "body" do
    controller_params = { "user_id" => 1 }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:create)).to(eq(false))
    expect(conversation.errors.full_messages.include?("Body datatype_mismatch")).to(eq(true))
    expect(conversation.error_options).to(eq(:body => ({ :expected_data_type => (String), :code => :missing_field }), :user_id => ({})))
    controller_params = { "user_id" => 1, :body => "" }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:create)).to(eq(false))
    expect(conversation.errors.full_messages.include?("Body blank")).to(eq(true))
    controller_params = { "user_id" => 1 }
    item = Helpdesk::Note.new
    item.build_note_body(:body => "", :body_html => "test")
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:update)).to(eq(true))
    controller_params = { "user_id" => 1, :body => true }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:create)).to(eq(false))
    expect(conversation.errors.full_messages.include?("Body datatype_mismatch")).to(eq(true))
  end
  it "body utf8 invalid sequences" do
    controller_params = { "user_id" => 1, :body => "" }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:create)).to be_falsey
    controller_params = { "user_id" => 1 }
    item = Helpdesk::Note.new
    invalid_utf8_str = "Jos\xE9 Iv\xE1n Gardu\xF1o C\xE1rdenas"
    item.build_note_body(:body => invalid_utf8_str, :body_html => invalid_utf8_str)
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?(:update)).to be_falsey
    expect(conversation.errors.key?(:utf8_invalid_sequences)).to(eq(true))
  end
  it "emails validation invalid" do
    controller_params = { "notify_emails" => (["fggg@ddd.com,ss@fff.com"]), "cc_emails" => (["fggg@ddd.com,ss@fff.com"]), "bcc_emails" => (["fggg@ddd.com,ss@fff.com"]) }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?).to(eq(false))
    errors = conversation.errors.full_messages
    expect(errors.include?("Cc emails array_invalid_format")).to(eq(true))
    expect(errors.include?("Bcc emails array_invalid_format")).to(eq(true))
    expect(errors.include?("Notify emails array_invalid_format")).to(eq(true))
  end
  it "attachment multiple errors" do
    allow(Account).to(receive(:current).and_return(Account.first))
    allow_any_instance_of(String).to(receive(:size).and_return(20000000))
    allow(::Ticket::TicketsValidationHelper).to(receive(:attachment_size).and_return(100))
    controller_params = { "user_id" => 1, :attachments => (["file.png"]), :body => Faker::Lorem.paragraph }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?).to(eq(false))
    errors = conversation.errors.full_messages
    expect(errors.include?("Attachments array_datatype_mismatch")).to(eq(true))
    expect(conversation.error_options).to(eq(:body => ({}), :user_id => ({}), :attachments => ({ :expected_data_type => "valid file format" })))
    expect((errors.count == 1)).to(be_truthy)


  end
  it "complex fields with nil" do
    controller_params = { "notify_emails" => nil, "cc_emails" => nil, "bcc_emails" => nil, :attachments => nil }
    item = nil
    conversation = Ticket::ConversationValidation.new(controller_params, item)
    expect(conversation.valid?).to(eq(false))
    errors = conversation.errors.full_messages
    expect(errors.include?("Notify emails datatype_mismatch")).to(eq(true))
    expect(errors.include?("Bcc emails datatype_mismatch")).to(eq(true))
    expect(errors.include?("Cc emails datatype_mismatch")).to(eq(true))
    expect(errors.include?("Attachments datatype_mismatch")).to(eq(true))

  end

  context 'when conversation_thread_info is missing or invalid' do
    it 'should raise error' do
      controller_params = { user_id: 1 }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: 'key/value pair', code: :missing_field }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: 'asd' }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: 'key/value pair', given_data_type: String, prepend_msg: :input_received }), user_id: ({})))
    end
  end

  context 'when conversation_thread_info is present' do
    it 'should raise error if thread_id is invalid' do
      controller_params = { user_id: 1, conversation_thread_info: { } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: :'Positive Integer', code: :missing_field, nested_field: :thread_id }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 'asda' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: :'Positive Integer', code: :datatype_mismatch, nested_field: :thread_id }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: -123 } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: :'Positive Integer', code: :invalid_value, nested_field: :thread_id }), user_id: ({})))
    end

    it 'should raise error if thread_url is invalid' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 123 } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, code: :missing_field, nested_field: :thread_url }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 123, thread_url: false } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, nested_field: :thread_url }), user_id: ({})))
    end

    it 'should raise error if channel_name is invalid' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 123, thread_url: 'http://dummy_conversation.com/123' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, code: :missing_field, nested_field: :channel_name }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 123, thread_url: 'http://dummy_conversation.com/123', channel_name: false } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, nested_field: :channel_name }), user_id: ({})))
    end

    it 'should raise error if context_id is invalid' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: :'Positive Integer', code: :missing_field, nested_field: :context_id }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 'asda' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: :'Positive Integer', code: :datatype_mismatch, nested_field: :context_id }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: -123 } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: :'Positive Integer', code: :invalid_value, nested_field: :context_id }), user_id: ({})))
    end

    it 'should raise error if context is invalid' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234 } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, code: :missing_field, nested_field: :context }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: false } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, nested_field: :context }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'problems' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info not_included')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ list: 'tickets', nested_field: :context }), user_id: ({})))
    end

    it 'should raise error if tool is invalid' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, code: :missing_field, nested_field: :tool }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: false } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, nested_field: :tool }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'zoom' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info not_included')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ list: 'ms_teams', nested_field: :tool }), user_id: ({})))
    end

    it 'should raise error if note_action_type is invalid' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, code: :missing_field, nested_field: :note_action_type }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: false } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ expected_data_type: String, nested_field: :note_action_type }), user_id: ({})))

      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'normal_note' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Conversation thread info not_included')).to(eq(true))
      expect(conversation.error_options).to(eq(conversation_thread_info: ({ list: 'CONVERSATION_NOTE,SUMMARY_NOTE', nested_field: :note_action_type }), user_id: ({})))
    end

    context 'if tool is ms teams or slack' do
      it 'should pass if all values are valid' do
        controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'CONVERSATION_NOTE' } }
        conversation = Ticket::ConversationValidation.new(controller_params, nil, false, 'create_collab_note')
        expect(conversation.valid?(:create_collab_note)).to(eq(true))

        controller_params[:conversation_thread_info][:tool] = 'slack'
        conversation = Ticket::ConversationValidation.new(controller_params, nil, false, 'create_collab_note')
        expect(conversation.valid?(:create_collab_note)).to(eq(true))
      end
    end

    it 'should pass if all values are valid' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'CONVERSATION_NOTE' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(true))

      controller_params[:conversation_thread_info][:tool] = 'slack'
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(true))
    end

    it 'should raise error if summary_text is invalid' do
      controller_params = { body: 'some body', user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'SUMMARY_NOTE' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages[0].include?('conversation thread info summary text string_type_value')).to(eq(true))

      controller_params = { body: 'some body', user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'SUMMARY_NOTE', summary_text: 123 } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages[0].include?('conversation thread info summary text string_type_value')).to(eq(true))
    end

    it 'should raise error if body is invalid and note_action_type is SUMMARY_NOTE' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'SUMMARY_NOTE', summary_text: 'Some text' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Body datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(body:({ expected_data_type: String, code: :missing_field }), conversation_thread_info: ({}), user_id: ({})))

      controller_params = { body: 123, user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'SUMMARY_NOTE', summary_text: 'Some text' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Body datatype_mismatch')).to(eq(true))
      expect(conversation.error_options).to(eq(body:({ expected_data_type: String, given_data_type: Integer, prepend_msg: :input_received }), conversation_thread_info: ({}), user_id: ({})))
    end
  end

  context 'when conversation_thread_info is valid' do
    it 'should pass if body is empty' do
      controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'CONVERSATION_NOTE' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(true))
    end

    it 'should raise error if body is invalid' do
      controller_params = { user_id: 1, body: 123, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'CONVERSATION_NOTE' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(false))
      expect(conversation.errors.full_messages.include?('Body string_type_value')).to(eq(true))

      # controller_params = { user_id: 1, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'CONVERSATION_NOTE' } }
      # item = Helpdesk::Note.new
      # invalid_utf8_str = "Jos\xE9 Iv\xE1n Gardu\xF1o C\xE1rdenas"
      # item.build_note_body(:body => invalid_utf8_str, :body_html => invalid_utf8_str)
      # conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      # expect(conversation.valid?(:create_collab_note)).to(eq(false))
      # expect(conversation.errors.full_messages.include?('Body string_type_value')).to(eq(true))
    end

    it 'should pass if body is valid' do
      controller_params = { user_id: 1, body: 'Sample body', conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: 234, context: 'tickets', tool: 'ms_teams', note_action_type: 'CONVERSATION_NOTE' } }
      item = nil
      conversation = Ticket::ConversationValidation.new(controller_params, item, false, 'create_collab_note')
      expect(conversation.valid?(:create_collab_note)).to(eq(true))
    end
  end
end
