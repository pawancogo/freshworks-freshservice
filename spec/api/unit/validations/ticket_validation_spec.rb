require 'spec_helper'
RSpec.describe Ticket::TicketValidation do
  def statuses
    statuses = []
    (2...7).map do |x|
      h = Helpdesk::TicketStatus.new
      h.status_id = x
      h.stop_sla_timer = true if [3, 4, 5, 6].include?(x)
      (statuses << h)
    end
    statuses
  end
  it "mandatory" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "requester_id" => 1, :description => Faker::Lorem.paragraph, :ticket_fields => ([]), :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(true))

  end
  it "email validation" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "email" => "fggg,ss@fff.com", :ticket_fields => ([]), :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?).to(eq(false))
    errors = ticket.errors.full_messages
    expect(errors.include?("Email invalid_format")).to(eq(true))
    expect(ticket.error_options).to(eq(:email => ({ :accepted => :"valid email address" })))

  end
  it "cc emails validation" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { :ticket_fields => ([]), "email" => "fgggss@fff.com", "cc_emails" => (["werewrwe@ddd.com, sdfsfdsf@ddd.com"]), :statuses => statuses }
    item = nil, ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?).to(eq(false))
    errors = ticket.errors.full_messages
    expect(errors.include?("Cc emails array_invalid_format")).to(eq(true))
    expect(ticket.error_options).to(eq(:email => ({}), :cc_emails => ({ :accepted => :"valid email address" })))

  end
  it "tags comma invalid" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "requester_id" => 1, :ticket_fields => ([]), :tags => (["comma,test"]), :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    errors = ticket.errors.full_messages
    expect(errors.include?("Tags special_chars_present")).to(eq(true))
    expect(ticket.error_options).to(eq(:requester_id => ({}), :tags => ({ :chars => "," })))

  end
  it "tags comma valid" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "requester_id" => 1, :description => Faker::Lorem.paragraph, :ticket_fields => ([]), :tags => (["comma", "test"]), :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(true))

  end
  it "attachment multiple errors" do
    allow(Account).to(receive(:current).and_return(Account.first))
    allow_any_instance_of(String).to(receive(:size).and_return(20000000))
    allow(::Ticket::TicketsValidationHelper).to(receive(:attachment_size).and_return(100))
    controller_params = { :requester_id => 1, :description => Faker::Lorem.paragraph, :ticket_fields => ([]), :attachments => (["file.png"]), :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    errors = ticket.errors.full_messages
    expect(errors.include?("Attachments array_datatype_mismatch")).to(eq(true))
    expect(ticket.error_options).to(eq(:requester_id => ({}), :description => ({}), :attachments => ({ :expected_data_type => "valid file format" })))
    expect((errors.count == 1)).to(be_truthy)


  end
  it "tags multiple errors" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "requester_id" => 1, :description => Faker::Lorem.paragraph, :ticket_fields => ([]), :tags => "comma,test", :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    errors = ticket.errors.full_messages
    expect(errors.include?("Tags datatype_mismatch")).to(eq(true))
    expect(ticket.error_options).to(eq(:requester_id => ({}), :description => ({}), :tags => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String) })))

  end
  it "custom fields multiple errors" do
    allow(Account).to(receive(:current).and_return(Account.first))
    allow(::Ticket::TicketsValidationHelper).to(receive(:data_type_validatable_custom_fields).and_return(CustomFieldValidatorTestHelper.data_type_validatable_custom_fields))
    controller_params = { "requester_id" => 1, :description => Faker::Lorem.paragraph, :ticket_fields => ([]), :custom_fields => "number1_1 = uioo", :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    errors = ticket.errors.full_messages
    expect(errors.include?("Custom fields datatype_mismatch")).to(eq(true))
    expect(ticket.error_options).to(eq(:requester_id => ({}), :description => ({}), :custom_fields => ({ :expected_data_type => "key/value pair", :prepend_msg => :input_received, :given_data_type => (String) })))


  end
  it "fr due by nil and due by nil when status is open" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "requester_id" => 1, :description => Faker::Lorem.paragraph, :ticket_fields => ([]), :statuses => statuses, :status => 2, :due_by => nil, :fr_due_by => nil }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(true))

  end
  it "fr due by not nil and due by not nil when status is closed" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "requester_id" => 1, :description => Faker::Lorem.paragraph, :ticket_fields => ([]), :statuses => statuses, :status => 5, :due_by => "", :fr_due_by => "" }.with_indifferent_access
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    errors = ticket.errors.full_messages
    expect(errors.include?("Due by cannot_set_due_by_fields")).to(eq(true))
    expect(errors.include?("Fr due by cannot_set_due_by_fields")).to(eq(true))
    expect(ticket.error_options).to(eq(:status => ({}), :requester_id => ({}), :description => ({}), :fr_due_by => ({ :code => :incompatible_field }), :due_by => ({ :code => :incompatible_field })))

  end
  it "status priority source invalid" do
    begin
      (allow(Account).to(receive(:current).and_return(Account.first))
      controller_params = { :status => true, :priority => true, :source => "3", :statuses => statuses, :ticket_fields => ([]) }
      item = nil
      ticket = ::Ticket::TicketValidation.new(controller_params, item)
      expect(ticket.valid?(:create)).to(eq(false))
      errors = ticket.errors.full_messages
      expect(errors.include?("Status not_included")).to(eq(true))
      expect(errors.include?("Priority not_included")).to(eq(true))
      expect(errors.include?("Source not_included")).to(eq(true))
      controller_params = { :status => "2", :priority => "2", :source => "", :statuses => statuses, :ticket_fields => ([]) }
      ticket = ::Ticket::TicketValidation.new(controller_params, item)
      expect(ticket.valid?(:create)).to(eq(false))
      errors = ticket.errors.full_messages
      expect(errors.include?("Status not_included")).to(eq(true))
      expect(errors.include?("Priority not_included")).to(eq(true))
      expect(errors.include?("Source not_included")).to(eq(true)))
    ensure

    end
  end
  it "complex fields with nil" do
    allow(Account).to(receive(:current).and_return(Account.first))
    controller_params = { "requester_id" => 1, :description => Faker::Lorem.paragraph, :statuses => statuses, :ticket_fields => ([]), :cc_emails => nil, :tags => nil, :custom_fields => nil, :attachments => nil }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    errors = ticket.errors.full_messages
    expect(errors.include?("Tags datatype_mismatch")).to(eq(true))
    expect(errors.include?("Custom fields datatype_mismatch")).to(eq(true))
    expect(errors.include?("Cc emails datatype_mismatch")).to(eq(true))
    expect(errors.include?("Attachments blank")).to(eq(true))
    expect(ticket.error_options).to(eq(:requester_id => ({}), :description => ({}), :attachments => ({}), :cc_emails => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => "Null" }), :tags => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => "Null" }), :custom_fields => ({ :expected_data_type => "key/value pair", :prepend_msg => :input_received, :given_data_type => "Null" })))

  end
  it "description" do
    allow(Account).to(receive(:current).and_return(Account.first))
    desc_field = mock("desc_field")
    allow(desc_field).to(receive(:required).and_return(true))
    allow(desc_field).to(receive(:default).and_return(true))
    allow(desc_field).to(receive(:name).and_return("description"))
    controller_params = { "requester_id" => 1, :ticket_fields => ([desc_field]), :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    expect(ticket.errors.full_messages.include?("Description datatype_mismatch")).to(eq(true))
    expect(ticket.error_options).to(eq(:description => ({ :expected_data_type => (String), :code => :missing_field }), :requester_id => ({})))
    controller_params = { "requester_id" => 1, :ticket_fields => ([desc_field]), :description => "", :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    expect(ticket.errors.full_messages.include?("Description blank")).to(eq(true))
    expect(ticket.error_options).to(eq(:requester_id => ({}), :description => ({ :expected_data_type => (String) })))
    controller_params = { "requester_id" => 1, :ticket_fields => ([desc_field]), :statuses => statuses }
    item = Helpdesk::Ticket.new
    item.ticket_body.description = ""
    item.ticket_body.description_html = "test"
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:update)).to(eq(false))
    expect(ticket.errors.full_messages.include?("Description blank")).to(eq(false))
    controller_params = { "requester_id" => 1, :ticket_fields => ([desc_field]), :description => true, :statuses => statuses }
    item = nil
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:create)).to(eq(false))
    expect(ticket.errors.full_messages.include?("Description datatype_mismatch")).to(eq(true))
    expect(ticket.error_options).to(eq(:requester_id => ({}), :description => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => "Boolean" })))

  end
  it "description utf8 invalid sequences" do
    allow(Account).to(receive(:current).and_return(Account.first))
    desc_field = mock("desc_field")
    allow(desc_field).to(receive(:required).and_return(true))
    allow(desc_field).to(receive(:default).and_return(true))
    allow(desc_field).to(receive(:name).and_return("description"))
    controller_params = { "requester_id" => 1, :ticket_fields => ([desc_field]), :statuses => statuses }
    item = Helpdesk::Ticket.new
    item.ticket_body.description = "Jos\\xE9 Iv\\xE1n Gardu\\xF1o C\\xE1rdenas"
    item.ticket_body.description_html = "<div>Jos\\xE9 Iv\\xE1n Gardu\\xF1o C\\xE1rdenas</div>"
    ticket = ::Ticket::TicketValidation.new(controller_params, item)
    expect(ticket.valid?(:update)).to be_falsey
    expect(ticket.errors.key?(:utf8_invalid_sequences)).to(eq(true))

  end
  it "outbound ticket update" do
    begin
      (allow(Account).to(receive(:current).and_return(Account.first))
      allow_any_instance_of(Account).to(receive(:compose_email_enabled?).and_return(true))
      controller_params = { "subject" => Faker::Lorem.paragraph, "description" => Faker::Lorem.paragraph, :ticket_fields => ([]), :statuses => statuses }
      item = Helpdesk::Ticket.new(:requester_id => 1, :status => 2, :priority => 3, :source => 10)
      ticket = ::Ticket::TicketValidation.new(controller_params, item)
      expect(ticket.valid?(:update)).to(eq(false))
      errors = ticket.errors.full_messages
      expect(errors.include?("Subject outbound_email_field_restriction")).to(eq(true))
      expect(errors.include?("Description outbound_email_field_restriction")).to(eq(true)))
    ensure


    end
  end
  it "update with valid source" do
    begin
      (allow(Account).to(receive(:current).and_return(Account.first))
      controller_params = { "description" => Faker::Lorem.paragraph, :ticket_fields => ([]), :statuses => statuses }
      item = Helpdesk::Ticket.new(:requester_id => 1, :status => 2, :priority => 3, :source => 12)
      ticket = ::Ticket::TicketValidation.new(controller_params, item)
      expect(ticket.valid?(:update)).to(eq(true)))
    ensure

    end
  end
  it "update with invalid source" do
    begin
      (allow(Account).to(receive(:current).and_return(Account.first))
      controller_params = { "description" => Faker::Lorem.paragraph, :ticket_fields => ([]), :statuses => statuses }
      item = Helpdesk::Ticket.new(:requester_id => 1, :status => 2, :priority => 3, :source => 13)
      ticket = ::Ticket::TicketValidation.new(controller_params, item)
      expect(ticket.valid?(:update)).to(eq(false)))
    ensure

    end
  end
end
