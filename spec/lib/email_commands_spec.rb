require 'spec_helper'
require "#{Rails.root}/lib/import/custom_field.rb"

RSpec.describe EmailCommands do
  include TicketHelper
	include EmailHelper
  include Import::CustomField
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper

	before_all do
    @primary_workspace = Workspace.primary_workspace.display_id
    abilities = Helpdesk::Roles::ESM_CORE_ROLES[2][1]
    role_args = {
      name: "Role #{Time.now.to_i}", default: false,
      privilege_list: abilities, role_type: Role::ROLE_TYPES[:data], modules_scope: Role.get_scopes(abilities)
    }
    test_role = RoleCreateService.new({role_params: role_args}).call
    ws_info = {
      workspace_info: [
        { workspace_id: @primary_workspace, observer_of: [], member_of: [], roles: [{ role_id: @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }, { role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']  }] }
      ]
    }
    user = add_test_esm_agent(@account, ws_info)
    @agent = user.agent
		clear_email_config
		restore_default_feature("reply_to_based_tickets")
		f = { :field_type=>"custom_text", :label=>"abcd", :label_in_portal=>"abcd", :description=>"", :position=>4, :active=>true, :required=>false, :required_for_closure=>false, :visible_in_portal=>true, :editable_in_portal=>true, :required_in_portal=>false, :field_options=>nil, :type=>"text" }
		@invalid_fields ||= []
		create_field(f, @account)
		@account.reload
		@to_email = @account.email_configs.first.to_email
	end

	after(:each) do
		@account.reload
		@account.make_current
		@ticket_size = @account.tickets.size
		@note_size = @account.notes.size
	end

	before(:each) do
		@account.reload		
		@account.make_current
		@ticket_size = @account.tickets.size
		@note_size = @account.notes.size
	end

	describe "Email commands" do

		it "change status with sendgrid" do
			email = new_email({email_config: @to_email, reply: @agent.user.email})
			email[:from] = @agent.user.email
			email[:text] = %(\n#{@account.email_cmds_delimeter} "status":"closed" #{@account.email_cmds_delimeter} \n)+email[:text]
			email[:html] = %(\n#{@account.email_cmds_delimeter} "status":"closed" #{@account.email_cmds_delimeter} \n)+email[:html]
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.status.should eql 5
		end

		it "change agent with sendgrid" do
			email = new_email({email_config: @to_email, reply: @agent.user.email})
			email[:from] = @agent.user.email
			email[:text] = %(\n#{@account.email_cmds_delimeter} "agent":"#{@account.agents.last.user.name}" #{@account.email_cmds_delimeter} \n)+email[:text]
			email[:html] = %(\n#{@account.email_cmds_delimeter} "agent":"#{@account.agents.last.user.name}" #{@account.email_cmds_delimeter} \n)+email[:html]
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.responder.id.should eql @account.agents.last.user.id
		end

		it "change agent with sendgrid assign to me" do
			email = new_email({email_config: @to_email, reply: @agent.user.email})
			email[:from] = @agent.user.email
			email[:text] = %(\n#{@account.email_cmds_delimeter} "agent":"me" #{@account.email_cmds_delimeter} \n)+email[:text]
			email[:html] = %(\n#{@account.email_cmds_delimeter} "agent":"me" #{@account.email_cmds_delimeter} \n)+email[:html]
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.responder.id.should eql @agent.user.id
		end

		it "change agent with sendgrid to email" do
			email = new_email({email_config: @to_email, reply: @agent.user.email})
			email[:from] = @agent.user.email
			email[:text] = %(\n#{@account.email_cmds_delimeter} "agent":"#{@account.agents.last.user.email}" #{@account.email_cmds_delimeter} \n)+email[:text]
			email[:html] = %(\n#{@account.email_cmds_delimeter} "agent":"#{@account.agents.last.user.email}" #{@account.email_cmds_delimeter} \n)+email[:html]
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.responder.id.should eql @account.agents.last.user.id
		end

		it "change type with sendgrid" do
			email = new_email({email_config: @to_email, reply: @agent.user.email})
			email[:from] = @agent.user.email
			email[:text] = %(\n#{@account.email_cmds_delimeter} "type":"Incident" #{@account.email_cmds_delimeter} \n)+email[:text]
			email[:html] = %(\n#{@account.email_cmds_delimeter} "type":"Incident" #{@account.email_cmds_delimeter} \n)+email[:html]
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.ticket_type.should eql "Incident"
		end

  # it "change group with sendgrid" do
  #     email = new_email({email_config: @to_email, reply: @agent.user.email})
  #     email[:from] = @agent.user.email
  #     email[:text] = %(\n#{@account.email_cmds_delimeter} "group":"Sales" #{@account.email_cmds_delimeter} \n)+email[:text]
  #     email[:html] = %(\n#{@account.email_cmds_delimeter} "group":"Sales" #{@account.email_cmds_delimeter} \n)+email[:html]
  #     Helpdesk::Email::IncomingEmailHandler.new(email).perform
  #     ticket = @account.tickets.last
  #     ticket_incremented?(@ticket_size)
  #     ticket.group.name.should eql "Sales"
  # end

    it "change source with sendgrid" do
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:text] = %(\n#{@account.email_cmds_delimeter} "source":"chat" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "source":"chat" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      ticket.source.should eql 4
    end

    # Will be fixed by VL - If label is changed it wont work
    # it 'change source and priority with sendgrid using custom label' do
    #   email = new_email({email_config: @to_email, reply: @agent.user.email})
    #   email[:from] = @agent.user.email
    #   ticket_field = account.ticket_fields.find_by(name: 'priority')
    #     ticket_field.update_attribute(:label , 'custompriority')
    #   email[:text] = %(\n#{@account.email_cmds_delimeter} "source":"chat", "custompriority":"medium" #{@account.email_cmds_delimeter} \n) + email[:text]
    #   email[:html] = %(\n#{@account.email_cmds_delimeter} "source":"chat", "custompriority":"medium" #{@account.email_cmds_delimeter} \n) + email[:html]
    #   Helpdesk::Email::IncomingEmailHandler.new(email).perform
    #   ticket = @account.tickets.last
    #   ticket_incremented?(@ticket_size)
    #   ticket.source.should eql 4
    # end

    it 'change urgency with sendgrid using custom field_options' do
      @account.enable_ticket_field_custom_label!
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      ticket_field = Account.current.ticket_fields.find_by(name: 'urgency')
      ticket_field.field_options = {}
      ticket_field.field_options[:agent_choices] = [{ option_id: 1, value: "Changed Low" }]
      ticket_field.save
      email[:text] = %(\n#{@account.email_cmds_delimeter} "source":"chat", "urgency":"Changed Low" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "source":"chat", "urgency":"Changed Low" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      ticket.urgency.should eql 1
    end

    it 'change impact with sendgrid using custom field_options' do
      @account.enable_ticket_field_custom_label!
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      ticket_field = Account.current.ticket_fields.find_by(name: 'impact')
      ticket_field.field_options = {}
      ticket_field.field_options[:agent_choices] = [{ option_id: 3, value: "Changed impact high" }]
      ticket_field.save
      email[:text] = %(\n#{@account.email_cmds_delimeter} "source":"chat", "impact":"Changed impact high" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "source":"chat", "impact":"Changed impact high" #{@account.email_cmds_delimeter} \n) + email[:html]
      Account.current.clear_ticket_fields_from_cache
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      ticket.impact.should eql 3
    end

    it 'change priority, impact, urgency using case insensitive value via email commands' do
      priority_matrix_feature = @account.features_included?(:priority_matrix)
      @account.features.priority_matrix.destroy if priority_matrix_feature
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:text] = %(\n#{@account.email_cmds_delimeter} "priority":"Urgent", "impact":"MEDIUM", "urgency":"HiGh" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "priority":"Urgent", "impact":"MEDIUM", "urgency":"HiGh" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      ticket.priority.should eql TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
      ticket.impact.should eql TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium]
      ticket.urgency.should eql TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]
    end

    it "should update the ticket custom field if the field label is location" do
      cus_tkt_field = create_custom_field_ticket('Location', :text)
      @account.clear_all_ticket_custom_fields
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:subject] = Faker::Lorem.words(number: 10).join(" ")
      email[:from] = @agent.user.email
      email[:text] = %(\n#{@account.email_cmds_delimeter} "Location":"test via email" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "Location":"test via email" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.find_by(subject: email[:subject])
      ticket.custom_field["location_#{@account.id}"].should eql 'test via email'
    end

    it "should update the ticket custom section field" do
      ticket_section_field = create_custom_dropdown_field_and_add_section
      field_choices = ticket_section_field.picklist_values.map(&:value)
      ticket_text_field = create_custom_field_ticket(random_ticket_field_label(10), :text)
      link_custom_field_to_section_field(ticket_section_field, ticket_text_field)
      ticket_section_field.reload
      @account.clear_all_ticket_custom_fields
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:subject] = Faker::Lorem.words(number: 10).join(" ")
      email[:from] = @agent.user.email
      email[:text] = %(\n#{@account.email_cmds_delimeter} "#{ticket_section_field.label}":"#{field_choices[0]}", "#{ticket_text_field.label}":"test section" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "#{ticket_section_field.label}":"#{field_choices[0]}", "#{ticket_text_field.label}":"test section" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.find_by(subject: email[:subject])
      ticket.custom_field[ticket_section_field.name].should eql field_choices[0]
      ticket.custom_field[ticket_text_field.name].should eql 'test section'
    end

    it "should create the ticket even if the custom field is not present" do
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:subject] = Faker::Lorem.words(number: 10).join(" ")
      email[:text] = %(\n#{@account.email_cmds_delimeter} "#{Faker::Name.name}":"test via email" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "#{Faker::Name.name}":"test via email" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket_incremented?(@ticket_size)
      @account.tickets.find_by(subject: email[:subject]).should_not be_nil
    end

    it "should create the ticket with category, subcategory, item fields" do
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:subject] = Faker::Lorem.words(number: 10).join(" ")
      email[:text] = %(\n#{@account.email_cmds_delimeter} "category":"Hardware", "subcategory":"Computer", "item":"Mac" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "category":"Hardware", "subcategory":"Computer", "item":"Mac" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket_incremented?(@ticket_size)
      tkt = @account.tickets.find_by(subject: email[:subject])
      expect(tkt).not_to be_nil
      expect(tkt.category).to eql('Hardware')
      expect(tkt.sub_category).to eql('Computer')
      expect(tkt.item_category).to eql('Mac')
    end

    it "should create the ticket with group" do
      group = @account.groups.first
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:subject] = Faker::Lorem.words(number: 10).join(" ")
      email[:text] = %(\n#{@account.email_cmds_delimeter} "group":"#{group.name}" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "group":"#{group.name}" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket_incremented?(@ticket_size)
      tkt = @account.tickets.find_by(subject: email[:subject])
      expect(tkt).not_to be_nil
      expect(tkt.group_id).to eql(group.id)
      expect(tkt.group.name).to eql(group.name)
    end

    it 'should execute the latest email command even if existing email thread contain any old email commands in the email body' do
      group = @account.groups.first
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:subject] = Faker::Lorem.words(number: 10).join(" ")
      email[:text] = "Hi, Plz check this. #{%(\n#{@account.email_cmds_delimeter} "urgency":"high","group":"#{group.name}" #{@account.email_cmds_delimeter} \n)}. On Tue, Feb 20, 2024 at 12:00 PM Arihant Jain <arihantkumar.jain@freshworks.com> wrote: Hi, its done. #{%(\n#{@account.email_cmds_delimeter} "status":"open","priority":"medium" #{@account.email_cmds_delimeter} \n)}."
      email[:html] = "<div>#{email[:text]}</di>"
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket_incremented?(@ticket_size)
      tkt = @account.tickets.find_by(subject: email[:subject])
      expect(tkt).not_to be_nil
      expect(tkt.urgency).to eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
      expect(tkt.group_id).to eql(group.id)
      expect(tkt.group.name).to eql(group.name)
    end

    it "should not perform the email command if process email commands raise the exception" do
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:subject] = Faker::Lorem.words(number: 10).join(" ")
      email[:text] = %(\n#{@account.email_cmds_delimeter} "group:Incident Team" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "group:Incident Team" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket_incremented?(@ticket_size)
      tkt = @account.tickets.find_by(subject: email[:subject])
      expect(tkt).not_to be_nil
      expect(tkt.group_id).to be_nil
    end

    it "should not perform the email command when processing email commands action raise the exception" do
      group = @account.groups.first
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:subject] = Faker::Lorem.words(number: 10).join(" ")
      email[:text] = %(\n#{@account.email_cmds_delimeter} "group":"#{group.name}" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "group":"#{group.name}" #{@account.email_cmds_delimeter} \n) + email[:html]
      allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:group).and_raise('Exception')
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket_incremented?(@ticket_size)
      tkt = @account.tickets.find_by(subject: email[:subject])
      expect(tkt).not_to be_nil
      expect(tkt.group_id).to be_nil
    end

   # it "change custom_field with sendgrid" do
   #     email = new_email({email_config: @to_email, reply: @agent.user.email})
   #     email[:from] = @agent.user.email
   #     email[:text] = %(\n#{@account.email_cmds_delimeter} "abcd":"1234" #{@account.email_cmds_delimeter} \n)+email[:text]
   #     email[:html] = %(\n#{@account.email_cmds_delimeter} "abcd":"1234" #{@account.email_cmds_delimeter} \n)+email[:html]
   #     Helpdesk::Email::IncomingEmailHandler.new(email).perform
   #     ticket = @account.tickets.last
   #     ticket_incremented?(@ticket_size)
   #     ticket.custom_field["abcd_1"].should eql "1234"
   # end

   it "private note in sendgrid" do
      ticket = @account.tickets.first
      note_size = ticket.notes.count
      email = new_email({email_config: @to_email, reply: @agent.user.email})
      email[:subject] = email[:subject] + "[#INC-#{ticket.display_id}]"
      email[:from] = @agent.user.email
      note_body = Faker::Lorem.words(number: 10).join(" ")
      email[:text] = %(\n#{@account.email_cmds_delimeter} "action":"note" #{@account.email_cmds_delimeter} \n) + note_body
      email[:html] = %(\n#{@account.email_cmds_delimeter} "action":"note" #{@account.email_cmds_delimeter} \n) + note_body
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      expect(ticket.notes.size).to eql note_size + 1
      expect(ticket.notes.last.private?).to be_eql(true)
      expect(ticket.notes.last.body).to include(note_body)
   end

   # it "change multiple with sendgrid" do
   #     email = new_email({email_config: @to_email, reply: @agent.user.email})
   #     email[:from] = @agent.user.email
   #     email[:text] = %(\n#{@account.email_cmds_delimeter} "source":"chat", "priority":"medium", "status":"closed", "agent":"me", "abcd":"1234" #{@account.email_cmds_delimeter} \n)+email[:text]
   #     email[:html] = %(\n#{@account.email_cmds_delimeter} "source":"chat", "priority":"medium", "status":"closed", "agent":"me", "abcd":"1234" #{@account.email_cmds_delimeter} \n)+email[:html]
   #     Helpdesk::Email::IncomingEmailHandler.new(email).perform
   #     ticket = @account.tickets.last
   #     ticket_incremented?(@ticket_size)
   #     ticket.source.should eql 7
   #     ticket.priority.should eql 2
   #     ticket.status.should eql 5
   #     ticket.responder.id.should eql @agent.user.id
   #     ticket.custom_field["abcd_1"].should eql "1234"
   # end
	end
end
