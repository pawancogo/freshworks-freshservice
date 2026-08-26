# frozen_string_literal: true
require 'spec_helper'

describe RuleEngine::Action do
  include TicketHelper
  include AttachmentHelper
  include WorkspacesHelper
  include GroupHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include WorkflowsHelper
  include AutomationsHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ModulesAssociationHelper

  before { @agent.make_current }
  before_all do
    @account.make_current
    @agent.make_current
    ActsAsTenant.current_tenant = @account
  end

  before(:each) do
    stub_attachment_virus_check
  end

  context 'Using Attachment placeholders' do
    it 'Should validate the note with attachment placeholder' do
      ticket = ticket_info
      act_hash = {name: 'add_note', body_html_add_note2: '<p>test</p><p><br></p><p><br></p>{{include_attachments}}\n', identity: 'add_note2'}
      engine = RuleEngine::Action.new(act_hash)
      engine.add_note(ticket)
      note = ticket.reload.notes.last
      assert note.attachments.count > 0
    end

    it 'Should validate the note attachment' do
      ticket = ticket_info
      attachments = ticket.attachments
      attachment_names = attachments.map(&:content_file_name)
      act_hash = {name: 'add_note', body_html_add_note2: '<p>test</p><p><br></p><p><br></p>{{include_attachments}}\n', identity: 'add_note2'}
      engine = RuleEngine::Action.new(act_hash)
      engine.add_note(ticket)
      ticket = ticket.reload
      note = ticket.notes.last
      assert_equal ticket.attachments, attachments
      assert_equal note.attachments.map(&:content_file_name), attachment_names
      assert note.attachments.count == 2
    end

    it 'Should validate the note without attachment placeholder' do
      ticket = ticket_info
      act_hash = {name: 'add_note', body_html_add_note2: '<p>test</p><p><br></p><p><br></p>\n', identity: 'add_note2'}
      engine = RuleEngine::Action.new(act_hash)
      engine.add_note(ticket)
      note = ticket.reload.notes.last
      assert note.attachments.count == 0
    end

    it 'Should validate ticket without attachment the note attachment' do
      ticket = ticket_without_attachment
      assert ticket.attachments.empty?
      act_hash = {name: 'add_note', body_html_add_note2: '<p>test</p><p><br></p><p><br></p>{{include_attachments}}\n', identity: 'add_note2'}
      engine = RuleEngine::Action.new(act_hash)
      engine.add_note(ticket)
      ticket = ticket.reload
      note = ticket.notes.last
      assert note.attachments.empty?
    end

    it 'Should validate the note without attachment placeholder' do
      ticket = ticket_without_attachment
      act_hash = {name: 'add_note', body_html_add_note2: '<p>test</p><p><br></p><p><br></p>\n', identity: 'add_note2'}
      engine = RuleEngine::Action.new(act_hash)
      engine.add_note(ticket)
      note = ticket.reload.notes.last
      assert note.attachments.count == 0
    end

    it 'Should add the description' do
      begin
        ticket = create_ticket({ status: 2 })
        change = create_change({ status: 2 })
        problem = create_problem({ status: 2 })
        release = create_release({ status: 2 })
        act_hash = { name: 'set_description', description: '<p><br></p>test<br></p>' }
        engine = RuleEngine::Action.new(act_hash, { rule: ticket })
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_action_change).and_return(true)
        engine.set_description(ticket)
        engine = RuleEngine::Action.new(act_hash)
        ticket.ticket_body.description = nil
        engine.set_description(ticket)
        engine.set_description(change)
        engine.set_description(problem)
        engine.set_description(release)
      rescue
        assert false
      end
    end

    context 'associated module placeholder' do

      before(:each) do
        @reader_data = {'60001' => {'bo_display_id' => 1, 'cate' => {'nested_fields' => {'cate_dd1_value' => 'Hardware', 'cate_dd2_value' => 'Computer', 'cate_dd3_value' => 'Mac',
         'cate_value' => 'Hardware,Computer,Mac'}}, 'bo_created_at' => 'Fri, 25 Mar, 2022 at 13:31 GMT +0530', 'bo_created_by' => '35380',
          'category_2' => {'nested_fields' => {'category_2_dd1_value' => 'Software', 'category_2_dd2_value' => 'MS Office', 'category_2_dd3_value' => nil, 'category_2_value' => 'Software,MS Office'}},
           'bo_updated_at' => 'Fri, 25 Mar, 2022 at 13:31 GMT +0530', 'category_2_dd2' => '12', 'category_2_dd3' => nil, 'bo_updated_by' => '35380', 'cate_dd2' => '2', 'cate_dd3' => '3',
            'category_2_dd1' => '11', 'cate_dd1' => '1', 'bo_created_at_iso' => '2022-03-25T08:01:22.395Z', 'bo_updated_at_iso' => '2022-03-25T08:01:22.395Z',
            'bo_created_by_value' => 'FSAgent1 Automation', 'bo_created_by_email' => 'fs.test12@gmail.com', 'bo_updated_by_value' => 'FSAgent1 Automation',
             'bo_updated_by_email' => 'fs.test12@gmail.com', 'cate_dd1_value' => 'Hardware', 'cate_dd2_value' => 'Computer', 'cate_dd3_value' => 'Mac',
              'cate_value' => 'Hardware,Computer,Mac', %w[cate_dd1 cate_dd2 cate_dd3] => {'nested_fields' => {'["cate_dd1", "cate_dd2", "cate_dd3"]_value' => ''}},
              '["cate_dd1", "cate_dd2", "cate_dd3"]_value' => '', 'category_2_dd1_value' => 'Software', 'category_2_dd2_value' => 'MS Office', 'category_2_dd3_value' => nil,
              'category_2_value' => 'Software,MS Office', %w[category_2_dd1 category_2_dd2 category_2_dd3] => {'nested_fields' => {'["category_2_dd1", "category_2_dd2", "category_2_dd3"]_value' => ''}},
              '["category_2_dd1", "category_2_dd2", "category_2_dd3"]_value' => '', 'node_label_id' => 'R1'}}
      end

      it 'Should add the note with reader placeholder associated changes for release' do
        @evaluate_on = Account.current.itil_changes.last
        @evaluate_on.instance_variable_set(:@workflow_meta, @reader_data)
        earlier_note_count = @evaluate_on.notes.count
        act_hash = {name: 'add_note', body_html_add_note0: "<p><br></p>{{R1.cate_value}}\n<p>{{R1.category_2_value}}<br></p>", identity: 'add_note0',
                    target_module: :associated_changes, parent_module: 'Itil::Release'}
        engine = RuleEngine::Action.new(act_hash)
        engine.add_note(@evaluate_on)
        @evaluate_on.save
        assert @evaluate_on.notes.count > earlier_note_count
        @evaluate_on.instance_variable_set(:@workflow_meta, {})
      end

      it 'Should add the note with reader placeholder associated_tickets for change' do
        @evaluate_on = Account.current.tickets.last
        @evaluate_on.instance_variable_set(:@workflow_meta, @reader_data)
        earlier_note_count = @evaluate_on.notes.count
        act_hash = {name: 'add_note', body_html_add_note0: '<p><br></p>{{R1.same_category_value}}\n<p>{{R1.category_value}}<br></p>', identity: 'add_note0',
                    target_module: :associated_tickets, parent_module: 'Itil::Change'}
        engine = RuleEngine::Action.new(act_hash)
        engine.add_note(@evaluate_on)
        @evaluate_on.save
        assert @evaluate_on.notes.count > earlier_note_count
        @evaluate_on.instance_variable_set(:@workflow_meta, {})
      end

      it 'Should add the note in associated_tickets for change update' do
        @evaluate_on = ticket_without_attachment
        change = create_change
        @account.tickets.permissible(@agent).visible.first
        @account.itil_changes.permissible(@agent).latest.first
        map_itil_records(@evaluate_on, change.id, :change_cause, :link)
        @evaluate_on.instance_variable_set(:@workflow_meta, @reader_data)
        earlier_note_count = @evaluate_on.notes.count
        act_hash = {name: 'add_note', body_html_add_note0: '<p>Test Note</p>', identity: 'add_note0',
        target_module: :associated_tickets, parent_module: 'Itil::Change_Caused'}
        engine = RuleEngine::Action.new(act_hash)
        engine.add_note(@evaluate_on)
        @evaluate_on.save
        assert @evaluate_on.notes.count > earlier_note_count
        expect(@evaluate_on.notes.last.body.include?('Test Note')).to eq(true)
      end

      it 'Should add the note in 2 associated_tickets for change update' do
        @evaluate_on_parent = ticket_without_attachment
        @evaluate_on_child = ticket_without_attachment
        change = create_change
        @account.tickets.permissible(@agent).visible.first
        @account.itil_changes.permissible(@agent).latest.first
        map_itil_records(@evaluate_on_child, change.id, :change_cause, :link)
        map_itil_records(@evaluate_on_parent, change.id, :change, :link)
        earlier_note_count_on_parent = @evaluate_on_parent.notes.count
        earlier_note_count_on_child = @evaluate_on_child.notes.count
        act_hash = {name: 'add_note', body_html_add_note0: '<p>Test Note</p>', identity: 'add_note0',
        target_module: :associated_tickets, parent_module: 'Itil::Change_Caused'}
        engine = RuleEngine::Action.new(act_hash)
        engine.add_note(@evaluate_on_child)
        @evaluate_on_parent.save
        act_hash[:parent_module] = 'Itil::Change'
        engine = RuleEngine::Action.new(act_hash)
        engine.add_note(@evaluate_on_parent)
        @evaluate_on_child.save
        assert @evaluate_on_parent.notes.count > earlier_note_count_on_parent
        assert @evaluate_on_child.notes.count > earlier_note_count_on_child
        expect(@evaluate_on_parent.notes.last.body.include?('Test Note')).to eq(true)
        expect(@evaluate_on_child.notes.last.body.include?('Test Note')).to eq(true)
      end

      it 'Should add the note with reader placeholder associated_tickets for problem' do
        @evaluate_on = Account.current.tickets.last
        @evaluate_on.instance_variable_set(:@workflow_meta, @reader_data)
        earlier_note_count = @evaluate_on.notes.count
        act_hash = {name: 'add_note', body_html_add_note0: '<p><br></p>{{R1.same_category_value}}\n<p>{{R1.category_value}}<br></p>', identity: 'add_note0',
                    target_module: :associated_tickets, parent_module: 'Itil::Problem'}
        engine = RuleEngine::Action.new(act_hash)
        engine.add_note(@evaluate_on)
        @evaluate_on.save
        assert @evaluate_on.notes.count > earlier_note_count
        @evaluate_on.instance_variable_set(:@workflow_meta, {})
      end

      it 'Should add the note with reader placeholder associated_problems for change' do
        @evaluate_on = Account.current.problems.last
        @evaluate_on.instance_variable_set(:@workflow_meta, @reader_data)
        earlier_note_count = @evaluate_on.notes.count
        act_hash = {name: 'add_note', body_html_add_note0: '<p><br></p>{{R1.same_category_value}}\n<p>{{R1.category_value}}<br></p>', identity: 'add_note0',
                    target_module: :associated_problems, parent_module: 'Itil::Change'}
        engine = RuleEngine::Action.new(act_hash)
        engine.add_note(@evaluate_on)
        @evaluate_on.save
        assert @evaluate_on.notes.count > earlier_note_count
        @evaluate_on.instance_variable_set(:@workflow_meta, {})
      end

      it 'Should add the note with reader placeholder ticket' do
        @evaluate_on = Account.current.tickets.last
        @evaluate_on.instance_variable_set(:@workflow_meta, @reader_data)
        earlier_note_count = @evaluate_on.notes.count
        act_hash = {name: 'add_note', body_html_add_note0: '<p><br></p>{{R1.same_category_value}}\n<p>{{R1.category_value}}<br></p>', identity: 'add_note0',
                    target_module: :associated_child_tickets, parent_module: 'Helpdesk::Ticket'}
        engine = RuleEngine::Action.new(act_hash)
        engine.add_note(@evaluate_on)
        @evaluate_on.save
        assert @evaluate_on.notes.count > earlier_note_count
        @evaluate_on.instance_variable_set(:@workflow_meta, {})
      end

    end

    it 'Attachment to be cleaned up in note is not saved in db' do
      ticket = ticket_info
      act_hash = {name: 'add_note', body_html_add_note2: '<p>test</p><p><br></p><p><br></p>{{include_attachments}}\n', identity: 'add_note2'}
      engine = RuleEngine::Action.new(act_hash)
      allow_any_instance_of(Helpdesk::Note).to receive(:save_note!).and_return(false)
      engine.add_note(ticket)
      note = ticket.notes.last
      assert note.new_record?
      assert note.attachments.count == 0
    end

    it 'should validate the email attachment' do
      ticket = ticket_info
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br>{{include_attachments}}<br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send(:send_internal_email, ticket, [])
      validation
    end

    it 'should validate the email attachment to requester' do
      ticket = ticket_info
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br>{{include_attachments}}<br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send_email_to_requester(ticket)
      validation
    end

    it 'should validate the email attachment' do
      ticket = ticket_info
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br>{{include_attachments}}<br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send(:send_internal_email, ticket, [])
      validation
    end

    it 'should validate the requester email attachment' do
      ticket = ticket_info
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br>{{include_attachments}}<br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send_email_to_requester(ticket)
      validation
    end

    it 'should validate the email attachment ticket without attachment with placeholder' do
      ticket = ticket_without_attachment
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br>{{include_attachments}}<br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send(:send_internal_email, ticket, [])
      validation
    end

    it 'should validate the email attachment to requester ticket without attachment with placeholder' do
      ticket = ticket_without_attachment
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br>{{include_attachments}}<br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send_email_to_requester(ticket)
      validation
    end

    it 'should validate the email attachment ticket without attachment without placeholder' do
      ticket = ticket_without_attachment
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br><br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send(:send_internal_email, ticket, [])
      validation
    end

    it 'should validate the email attachment to requester ticket without attachment without placeholder' do
      ticket = ticket_without_attachment
      act_hash = { name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br><br></p>\n', email_from: @account.primary_email_config.id }
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send_email_to_requester(ticket)
      validation
    end

    it 'should validate send_email_to_group' do
      ticket = ticket_without_attachment({}, create_group(@account, { name: Faker::Lorem.word }))
      act_hash = {name: 'send_email_to_group', email_subject: 'test1', email_body: '<p>Requester EMAIl<br><br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send_email_to_group(ticket)
      validation
    end

    it 'should validate send_email_to_agent' do
      ticket = ticket_without_attachment
      act_hash = {name: 'send_email_to_agent', email_subject: 'test1', email_body: '<p>Requester EMAIl<br><br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      # Need to enhance this usecase
      validation = engine.send_email_to_agent(ticket)
      validation
    end

    it 'ESM with current_workspace should validate the email attachment ticket without attachment without placeholder' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        ticket = ticket_without_attachment(workspace_id: primary_workspace.display_id)
        act_hash = {name: 'send_email_to_requester', email_subject: 'test1', email_from: @account.primary_email_config.id, email_body: '<p>Requester EMAIl<br><br></p>\n'}
        engine = RuleEngine::Action.new(act_hash)
        validation = engine.send_email_to_requester(ticket)
        validation
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'ESM with current_workspace reply_email_config' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        problem = create_problem({workspace_id: primary_workspace.display_id, requester_id: @account.users.first.id}, create_group(@account, { name: Faker::Lorem.word }))
        problem.workspace.reload
        email_config = problem.reply_email_config
        assert email_config.present?
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'ESM with current_workspace problem primary_email_config' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        problem = create_problem({workspace_id: primary_workspace.display_id, requester_id: @account.users.first.id}, create_group(@account, { name: Faker::Lorem.word }))
        problem.workspace.reload
        problem.email_config = problem.reply_email_config
        problem.save!
        email_config = problem.reply_email_config
        assert email_config.present?
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'ESM without current_workspace should validate the email attachment ticket without attachment without placeholder' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        primary_workspace = Account.current.workspaces.find_by(primary: true)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        ticket = ticket_without_attachment(workspace_id: primary_workspace.display_id)
        act_hash = {name: 'send_email_to_requester', email_subject: 'test1', email_from: @account.primary_email_config.id, email_body: '<p>Requester EMAIl<br><br></p>\n'}
        engine = RuleEngine::Action.new(act_hash)
        validation = engine.send_email_to_requester(ticket)
        validation
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'ESM with current_workspace should validate send_email_to_group' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        ticket = ticket_without_attachment({workspace_id: primary_workspace.display_id}, create_group(@account, { name: Faker::Lorem.word }))
        act_hash = {name: 'send_email_to_group', email_subject: 'test1', email_from: @account.primary_email_config.id, email_body: '<p>Requester EMAIl<br><br></p>\n'}
        engine = RuleEngine::Action.new(act_hash)
        validation = engine.send_email_to_group(ticket)
        validation
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'ESM with current_workspace should validate send_email_to_agent' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        ticket = ticket_without_attachment({workspace_id: primary_workspace.display_id}, create_group(@account, { name: Faker::Lorem.word }))
        act_hash = {name: 'send_email_to_agent', email_subject: 'test1', email_from: @account.primary_email_config.id, email_body: '<p>Requester EMAIl<br><br></p>\n'}
        engine = RuleEngine::Action.new(act_hash)
        validation = engine.send_email_to_agent(ticket)
        validation
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'ESM with current_workspace should validate make_approval' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        ticket = ticket_without_attachment({workspace_id: primary_workspace.display_id}, create_group(@account, { name: Faker::Lorem.word }))
        act_hash = {name: 'make_approval', email_subject: 'test1', email_from: @account.primary_email_config.id, email_body: '<p>Requester EMAIl<br><br></p>\n'}
        engine = RuleEngine::Action.new(act_hash)
        validation = engine.make_approval(ticket, @account.users.first, @account.users.last, ticket.approvals&.first, false)
        validation
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'should validate make_approval onboarding? flow' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:onboarding?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        ticket = ticket_without_attachment({workspace_id: primary_workspace.display_id}, create_group(@account, { name: Faker::Lorem.word }))
        act_hash = { name: 'make_approval', email_subject: 'test1', email_from: @account.primary_email_config.id, email_body: '<p>Requester EMAIl<br><br></p>\n' }
        engine = RuleEngine::Action.new(act_hash)
        validation = engine.make_approval(ticket, @account.users.first, @account.users.last, ticket.approvals&.first, true)
        validation
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'ESM with current_workspace should validate send_email_to' do
      begin
        @account.make_current

        Account.current.remove_instance_variable(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
        allow_any_instance_of(RuleEngine::Action).to receive(:doer).and_return(@account.agents.first.user)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        engine = RuleEngine::Action.new({ name: 'send_email_to', email_subject: 'test1', email_to: [-1, Va::Action::EVENT_PERFORMER, '', '', '', 12].join(','), email_from: @account.primary_email_config.id, email_body: '<p>Requester EMAIl<br><br></p>\n'})
        validation = engine.send_email_to(ticket_without_attachment({workspace_id: primary_workspace.display_id}, create_group(@account, { name: Faker::Lorem.word })))
        validation
      ensure
        Account.current.instance_variable_set(:"@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}", Account.current)

      end
    end

    it 'should validate the email attachment' do
      ticket = ticket_info
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br>{{include_attachments}}<br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      value = engine.send(:include_attachment, act_hash, ticket)
      assert value[:attachment].size == ticket.attachments.count
      assert_equal ticket.attachments, value[:attachment]
    end

    it 'should validate the email without placeholder attachment' do
      ticket = ticket_info
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br><br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      value = engine.send(:include_attachment, act_hash, ticket)
      assert value.empty?
    end

    it 'Should get tickets without attachment info for email with placeholder' do
      ticket = ticket_without_attachment
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl  {{include_attachments}} <br><br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      value = engine.send(:include_attachment, act_hash, ticket)
      assert value[:attachment].empty?
    end

    it 'Should get tickets without attachment info for email without placeholder' do
      ticket = ticket_without_attachment
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br><br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      value = engine.send(:include_attachment, act_hash, ticket)
      assert value.empty?
    end

    it 'Should get tickets with attachment info for email with placeholder' do
      ticket = ticket_without_attachment
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br>{{include_attachments}}<br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      value = engine.send(:include_attachment, act_hash, ticket)
      assert !value.empty?
    end

    it 'Should get tickets without attachment info for email without placeholder' do
      ticket = ticket_without_attachment
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>Requester EMAIl<br><br></p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      value = engine.send(:include_attachment, act_hash, ticket)
      assert value.empty?
    end

    it 'Should test update_ticket_due_by method' do
      ticket = ticket_info
      act_hash = {value: Time.zone.now + 15.days}

      RuleEngine::Action.new(act_hash).update_ticket_due_by(ticket)

      expect(ticket.due_by.to_s).to eq(act_hash[:value].to_s)
      expect(ticket.manual_dueby).to eq(true)
    end

    it 'Should test update_ticket_due_by method when due_by is less than created_at' do
      ticket = ticket_info
      ticket_due_by = ticket.due_by
      act_hash = {value: ticket.created_at - 15.days}

      RuleEngine::Action.new(act_hash).update_ticket_due_by(ticket)

      expect(ticket.due_by).to eq(ticket_due_by)
    end

    it 'Should test add task with esm enabled' do
      ticket = Account.current.tickets.last
      primary_ws = Workspace.primary_workspace
      allow_any_instance_of(Account).to receive(:workspace_ids_from_cache).and_return([Workspace.primary_workspace.display_id])
      act_hash = {name: 'add_task', identity: 'add_task1', add_task1: 'task 1', workspace_id: primary_ws.display_id, note: '', group_belongs: '', assign_to: '0', notify_before: '0', due_in: '1800'}
      RuleEngine::Action.new(act_hash).add_task(ticket)
    end

    context 'Workflow Quick win' do
      it 'Task should be created in the parent entities workspace' do
        # workspace_id is passed as 0 in act_hash
        group = Account.current.groups.first
        group.agents << User.current
        group.save!
        ticket = ticket_without_attachment({ workspace_id: 3 })
        ticket.owner_id = User.current.id
        ticket.group_id = group.id
        ticket.save!
        Account.current.itil_tasks.delete_all

        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        act_hash = { name: 'add_task', identity: 'add_task1', add_task1: 'task 1', workspace_id: '0', note: '',
                     group_belongs: '0', assign_to: '0', notify_before: '0', due_in: '1800' }
        RuleEngine::Action.new(act_hash).add_task(ticket)
        task = Account.current.itil_tasks.find_by(taskable_id: ticket.id)
        expect(task.workspace_id).to eq(ticket.workspace_id)
        expect(task.group_id).to eq(ticket.group_id)
        expect(task.owner_id).to eq(ticket.owner_id)

        Account.current.itil_tasks.delete_all
        # convert the multi ws to single ws, 0 should not assign from ticket for ws, agent, group
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
        RuleEngine::Action.new(act_hash).add_task(ticket)
        task = Account.current.itil_tasks.find_by(taskable_id: ticket.id)
        expect(task.workspace_id).to eq(2)
        expect(task.group_id).to eq(nil)
        expect(task.owner_id).to eq(nil)

        Account.current.itil_tasks.delete_all
        # dummy update with single ws(removed ws) and converts back to multi should still create task in primary ws, agent, group = nil
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
        act_hash.delete(:workspace_id)
        RuleEngine::Action.new(act_hash).add_task(ticket)
        task = Account.current.itil_tasks.find_by(taskable_id: ticket.id)
        expect(task.workspace_id).to eq(2)
        expect(task.group_id).to eq(nil)
        expect(task.owner_id).to eq(nil)
      end

      it 'Task should be created in the primary workspace - if flag is disabled' do
        # even workspace_id is passed as 0 in act_hash if flag is disabled, the task should be created in primary ws
        ticket = ticket_without_attachment({ workspace_id: 3 })
        Account.current.itil_tasks.delete_all

        act_hash = { name: 'add_task', identity: 'add_task1', add_task1: 'task 1', workspace_id: '0', note: '',
                     group_belongs: '0', assign_to: '0', notify_before: '0', due_in: '1800' }
        RuleEngine::Action.new(act_hash).add_task(ticket)
        expect(Account.current.itil_tasks.find_by(taskable_id: ticket.id).workspace_id).to eq(2)
        obj = Object.new.extend(Va::Action)
        result = obj.send(:task_group_agent, 'task_group_agent')
        expect(result).to eq(false)
      end
    end

    it 'should fail while setting workspace' do
      ticket = ticket_without_attachment
      act_hash = { value: rand(1..9) }
      engine = RuleEngine::Action.new(act_hash)
      engine.send(:workspace_id, ticket)
    end

    it 'should add task' do
      ticket = ticket_without_attachment
      act_hash = { name: :add_task, title: Faker::Lorem.characters(number: 30), note: '', group_belongs: '', assign_to: '' , notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0}
      engine = RuleEngine::Action.new(act_hash)
      engine.send(:add_task, ticket)
    end

    it 'should get a group' do
      group = @account.groups.first
      ticket = ticket_without_attachment
      engine = RuleEngine::Action.new({email_to: 0})
      engine.safe_send(:get_group, ticket)
      engine = RuleEngine::Action.new({email_to: group.id})
      engine.safe_send(:get_group, ticket)
    end
  end

  context 'ESM enabled actions' do
    before do

      @primary_workspace = Account.current.workspaces.find_by(primary: true)

      allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
    end

    it 'should set workspace' do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      act_hash = { value: @primary_workspace.display_id }
      allow_any_instance_of(Helpdesk::Ticket).to receive(:nullify_workspace_fields).and_return(true)
      engine = RuleEngine::Action.new(act_hash)
      engine.send(:workspace_id, ticket)
      expect(ticket.workspace_id).to eq(@primary_workspace.display_id)
    end

    it 'should add task' do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      @primary_workspace = Account.current.workspaces.find_by(primary: true)

      allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      act_hash = { name: :add_task, title: Faker::Lorem.characters(number: 30), note: '', group_belongs: '', assign_to: '' , notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0}
      engine = RuleEngine::Action.new(act_hash)
      engine.send(:add_task, ticket)
      expect(ticket.itil_tasks.count).to eq(1)
    end

    it 'should add task with ola_policy_id absent' do
      Account.find(@account.id).make_current
      @account = Account.current
      @primary_workspace = Account.current.workspaces.find_by(primary: true)

      allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      allow_any_instance_of(Itil::ItTask).to receive_message_chain(:ola_policy_id, :present?).and_return(false)
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      act_hash = { name: :add_task, title: Faker::Lorem.characters(number: 30), note: '', group_belongs: '', assign_to: '' , notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0}
      engine = RuleEngine::Action.new(act_hash)
      engine.send(:add_task, ticket)
      expect(ticket.itil_tasks.count).to eq(1)
    end
  end

  context 'MSP enabled placeholders substitution', account_mode: :msp do
    it 'should substitute placeholders' do
      ticket = ticket_without_attachment
      allow(ticket).to receive(:reply_email_config).and_return(@account.primary_email_config)
      act_hash = {name: 'send_email_to_requester', email_subject: 'test1',
                  email_body: '<p>This is the sample email {{service_desk_url}}</p>\n'}
      engine = RuleEngine::Action.new(act_hash)
      engine.send(:send_email_to_requester, ticket)
    end
  end

  context 'Add Task Action Node' do
    include FormFieldTestHelper

    def create_custom_fields
      delete_custom_fields
      [:date, :decimal, :boolean].each { |type| create_custom_field(type) }
      create_custom_field(:string, { column_name: 'cf_blob01' })
      create_custom_field(:text, { column_name: 'cf_blob02' })
    end

    def task_form_setup
      Account.current.ticket_task_form.destroy if Account.current.ticket_task_form
      ticket_task_form = Account.current.build_ticket_task_form(name: 'Ticket Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
      ticket_task_form.save!
    end

    def form
      Account.current.ticket_task_form
    end

    def field_class
      Itil::ItTaskFormField
    end

    def create_supervisor
      supervisor = create_supervisor_rule(account_id: @account.id)
      supervisor.workspace_id = @account.global_workspace_from_cache.display_id
      supervisor.save(validate: false)
      supervisor
    end

    before(:each) do
      @primary_workspace = Account.current.workspaces.find_by(primary: true)
      task_form_setup
      allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      create_custom_fields
    end

    it 'should add task with all attributes - scenario 2' do
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      create_custom_field(:dropdown, { name: 'cf_new_test_dropdown1', column_name: 'cf_number01', label: 'New Test Dropdown1', choices: [{id: 1, value: Faker::Name.name, position: 1}] })
      create_custom_field(:dropdown, { name: 'cf_new_test_dropdown2', column_name: 'cf_number02', label: 'New Test Dropdown2', choices: [{id: 1, value: Faker::Name.name, position: 1}] })
      create_custom_field(:bigint, { name: 'cf_number_field1', label: 'Number Field 1', column_name: 'cf_bigint01' })
      create_custom_field(:bigint, { name: 'cf_number_field2', label: 'Number Field 2', column_name: 'cf_bigint02' })
      act_hash = {name: :add_task, title: Faker::Lorem.characters(number: 30), note: '', assign_to: '' , notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0, custom_field: {cf_custom_string: Faker::Name.name, cf_custom_text: Faker::Lorem.paragraph, cf_new_test_field: Faker::Name.name, cf_new_test_dropdown1: 1, cf_new_test_dropdown2: 12345, cf_number_field1: '123', cf_number_field2: ''}}
      engine = RuleEngine::Action.new(act_hash)
      engine.send(:add_task, ticket)
      expect(ticket.itil_tasks.count).to eq(1)
    end

    it 'should add task without custom fields via workflow action node - scenario 3' do
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      test_workflow = create_workflow_base({name: 'Test workflow', description: '', status: Workflow::STATES[:active], workspace_id: @primary_workspace.display_id, module_id: 1})
      test_event_node = create_event({wf_node: 1, data: {}, flow: {}, label: 'Test event node', workspace_id: @primary_workspace.display_id}, test_workflow.id)
      act_hash = {name: :add_task, title: Faker::Lorem.characters(number: 30), note: '', assign_to: @agent.id , notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0}
      engine = RuleEngine::Action.new(act_hash, {rule: test_event_node})
      engine.send(:add_task, ticket)
      expect(ticket.itil_tasks.count).to eq(1)
    end

    it 'should add task without custom fields via va_rule - scenario_automation/supervisor - scenario 4' do
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      test_supervisor = create_supervisor
      act_hash = {name: :add_task, title: Faker::Lorem.characters(number: 30), note: '', assign_to: @agent.id , notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0}
      engine = RuleEngine::Action.new(act_hash, {rule: test_supervisor})
      engine.send(:add_task, ticket)
      expect(ticket.itil_tasks.count).to eq(1)
    end

    it 'should not create task when there is a validation error' do
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      group = create_group(@account, { name: Faker::Lorem.word })
      ticket.status = 1
      # invalid agent-group combination
      act_hash = {name: :add_task, title: Faker::Lorem.characters(number: 30), note: '', group_belongs: group.id, assign_to: @agent.id, notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0}
      engine = RuleEngine::Action.new(act_hash)
      engine.send(:add_task, ticket)
      expect(ticket.itil_tasks.count).to eq(0)
    end

    it 'should not create task via ticket automator when the title is empty' do
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      Thread.current[:"va_action_#{ticket.id}_#{@account.id}"] = true
      test_workflow = create_workflow_base({name: 'Test workflow', description: '', status: Workflow::STATES[:active], workspace_id: @primary_workspace.display_id, module_id: 1})
      test_event_node = create_event({wf_node: 1, data: {}, flow: {}, label: 'Test event node', workspace_id: @primary_workspace.display_id}, test_workflow.id)
      act_hash = {name: :add_task, title: '', note: '', assign_to: @agent.id , notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0}
      engine = RuleEngine::Action.new(act_hash, {rule: test_event_node})
      engine.send(:add_task, ticket)
      expect(ticket.itil_tasks.count).to eq(0)
    ensure
      Thread.current[:"va_action_#{ticket.id}_#{@account.id}"] = nil
    end

    it 'should not create task via task automator when the title is empty' do
      allow_any_instance_of(Itil::ItTask).to receive(:collect_task_state_changes).and_return(true)
      ticket = ticket_without_attachment(workspace_id: @primary_workspace.display_id)
      task = create_task(taskable_id: ticket.id, taskable_type: ticket.class.to_s, user_id: @agent.id, owner_id: @agent.id, skip_validation: true)
      Thread.current[:"va_action_#{task.id}_#{@account.id}"] = true
      test_workflow = create_workflow_base({name: 'Test workflow', description: '', status: Workflow::STATES[:active], workspace_id: @primary_workspace.display_id, module_id: Workflow::WF_MODULES_LIST['ittask']})
      test_event_node = create_event({wf_node: 1, data: {}, flow: {}, label: 'Test event node', workspace_id: @primary_workspace.display_id}, test_workflow.id)
      act_hash = {name: :add_task, title: '', note: '', assign_to: @agent.id , notify_before: '0', due_in: '1800', add_task0: :Task, identity: :add_task0}
      engine = RuleEngine::Action.new(act_hash, {rule: test_event_node})
      engine.send(:add_task, ticket)
      expect(ticket.itil_tasks.count).to eq(1)
    ensure
      Thread.current[:"va_action_#{task.id}_#{@account.id}"] = nil
    end
  end

  it 'Should execute the set_requester and set_request_for actions as per configuration' do
    tl = ::Utils::TaggedLogger

    act_on = @account.tickets.reorder('id').first
    r = act_on.requester
    rf = @account.users.find_by(id: act_on.itil_ticket.requested_for)
    u1 = @account.users.where.not(id: [r.id, rf.id]).reorder('id').offset(0).limit(1).first
    u2 = @account.users.where.not(id: [r.id, rf.id]).reorder('id').offset(1).limit(1).first

    rf1 = Faker::Lorem.characters(number: 10)
    item1 = Faker::Number.number(digits: 5)
    cif1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cif2 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cil = "#{Faker::Lorem.characters(number: 10)}.#{Faker::Lorem.characters(number: 10)}"
    luf1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    luf2 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    ri = OpenStruct.new(lookup_ids_hash: {cif1 => u2.id})
    rule = Workflow::WorkflowEvent.new

    allow_any_instance_of(Account).to receive(:er_wf_set_req?).and_return(true)
    allow(act_on).to receive(:field_value) do |a, _|
      case a
      when luf1 then u1.id
      when luf2 then raise
      end
    end
    allow(act_on).to receive(:department_head).and_return(nil)
    allow(act_on).to receive(:actual_requester).and_return(nil)
    allow_any_instance_of(BusinessCalendar.const_get(:ActiveRecord_AssociationRelation)).to receive(:maximum).and_return(nil)
    assoc = Catalog::RequestedItem.const_get(:ActiveRecord_AssociationRelation)
    allow_any_instance_of(assoc).to receive(:find_by).and_return(ri)
    su = @account.system_user_from_cache

    tests =
      [
        [{case: 10, req_for_after: u1, req_after: u1, test_status: true},
          {value: u1.id, parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1', multilevel_label: "R1.#{rf1}",
            readers: [{'id' => 'R1', 'node_id' => 60001, 'value' => u1.id, 'name' => "R1.#{rf1}", 'parent' => 'reader'}]}],
        [{case: 20, req_for_after: rf, req_after: r, test_status: false},
          {value: Va::Action::DEPARTMENT_HEAD}],
        [{case: 30, req_for_after: rf, req_after: r, test_status: false},
          {value: Va::Action::REPORTING_MANAGER}],
        [{case: 40, req_for_after: u1, req_after: u1, test_status: true},
          {lookup_data: [luf1], value: []}],
        [{case: 50, req_for_after: u2, req_after: u2, test_status: true},
          {value: cif1, sr_lookup_fields: {item1 => [{'name' => cil, 'value' => cif1}]}}],
        [{case: 60, req_for_after: rf, req_after: r, test_status: false},
          {value: cif2, sr_lookup_fields: {item1 => [{'name' => cil, 'value' => cif2}]}}],
        [{case: 70, req_for_after: u1, req_after: u1, test_status: true},
          {value: u1.id}],
        [{case: 75, req_for_after: su, req_after: su, test_status: true},
          {value: su.id}],
        [{case: 80, req_for_after: rf, req_after: r, test_status: false},
          {value: -Faker::Number.number(digits: 5).to_i}],
        [{case: 90, req_for_after: rf, req_after: r, test_status: nil},
          {lookup_data: [luf2], value: []}],
      ]

    tests.each do |testd, act|
      tl.info("test_data = #{testd} | action = #{act}", 'SetReq', sout: 1)

      act[:name] = 'set_requester'
      act_on.requester = r

      re = RuleEngine::Action.new(act)
      rule.instance_variable_set('@action_changes', {})
      re.instance_variable_set('@external_attr', {rule: rule})

      re.set_requester(act_on)
      res = rule.instance_variable_get('@action_changes').try(:dig, :set_requester, 0, :status)

      expect(res).to eq(testd[:test_status])
      if r.id != testd[:req_after].id
        expect(act_on.changes.key?('requester_id')).to be_truthy
        expect(act_on.changes['requester_id']).to eq([r.id, testd[:req_after].id])
      else
        expect(act_on.changes.key?('requester_id')).not_to be_truthy
      end
    end

    allow(act_on).to receive(:service_request?).and_return(true)

    tests.each do |testd, act|
      tl.info("test_data = #{testd} | action = #{act}", 'SetReqFor', sout: 1)

      act[:name] = 'set_request_for'
      act_on.itil_ticket.requested_for = rf.id

      re = RuleEngine::Action.new(act)
      rule.instance_variable_set('@action_changes', {})
      re.instance_variable_set('@external_attr', {rule: rule})

      re.set_request_for(act_on)
      res = rule.instance_variable_get('@action_changes').try(:dig, :set_request_for, 0, :status)

      expect(res).to eq(testd[:test_status])
      if rf.id != testd[:req_for_after].id
        expect(act_on.itil_ticket.changes.key?('requested_for')).to be_truthy
        expect(act_on.itil_ticket.changes['requested_for']).to eq([rf.id, testd[:req_for_after].id])
      else
        expect(act_on.itil_ticket.changes.key?('requested_for')).not_to be_truthy
      end
    end

    act_on = @account.itil_changes.reorder('id').first
    r = act_on.requester
    allow_any_instance_of(Itil::ChangeField).to receive(:populate_users).and_return(false)
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    tests =
      [
        [{case: 10, req_after: u1, test_status: true, pop_users: true},
          {value: u1.id}],
        [{case: 20, req_after: r, test_status: false, pop_users: false},
          {value: u1.id}],
      ]
    tests.each do |testd, act|
      tl.info("test_data = #{testd} | action = #{act}", 'SetReq', sout: 1)

      act[:name] = 'set_requester'
      act_on.requester = r

      Itil::ChangeField.any_instance.unstub(:populate_users)
      allow_any_instance_of(Itil::ChangeField).to receive(:populate_users).and_return(testd[:pop_users])
      re = RuleEngine::Action.new(act)
      rule.instance_variable_set('@action_changes', {})
      re.instance_variable_set('@external_attr', {rule: rule})

      re.set_requester(act_on)
      res = rule.instance_variable_get('@action_changes').try(:dig, :set_requester, 0, :status)

      expect(res).to eq(testd[:test_status])
      if r.id != testd[:req_after].id
        expect(act_on.changes.key?('requester_id')).to be_truthy
        expect(act_on.changes['requester_id']).to eq([r.id, testd[:req_after].id])
      else
        expect(act_on.changes.key?('requester_id')).not_to be_truthy
      end
    end

    act_on = @account.tickets.reorder('id').first
    r = act_on.requester
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    allow_any_instance_of(User).to receive(:belongs_to_workspace?).and_return(false)
    tests =
      [
        [{case: 101, req_after: u1, test_status: true, belongs_to_workspace: true},
          {value: u1.id}],
        [{case: 201, req_after: r, test_status: false, belongs_to_workspace: false},
          {value: u2.id}],
      ]
    tests.each do |testd, act|
      tl.info("test_data = #{testd} | action = #{act}", 'SetReq', sout: 1)

      act[:name] = 'set_requester'
      act_on.requester = r

      re = RuleEngine::Action.new(act)
      rule.instance_variable_set('@action_changes', {})
      re.instance_variable_set('@external_attr', {rule: rule})

      User.any_instance.unstub(:belongs_to_workspace?)
      allow_any_instance_of(User).to receive(:belongs_to_workspace?).and_return(testd[:belongs_to_workspace])

      re.set_requester(act_on)
      res = rule.instance_variable_get('@action_changes').try(:dig, :set_requester, 0, :status)

      expect(res).to eq(testd[:test_status])
      if r.id != testd[:req_after].id
        expect(act_on.changes.key?('requester_id')).to be_truthy
        expect(act_on.changes['requester_id']).to eq([r.id, testd[:req_after].id])
      else
        expect(act_on.changes.key?('requester_id')).not_to be_truthy
      end
    end

    # Test set_request_for for MSP mode with workspace validation
    act_on = @account.tickets.reorder('id').first
    r = act_on.requester
    rf = r
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    allow_any_instance_of(User).to receive(:belongs_to_workspace?).and_return(false)
    allow(act_on).to receive(:service_request?).and_return(true)

    tests =
      [
        [{case: 301, req_for_after: u1, test_status: true, belongs_to_workspace: true},
          {value: u1.id}],
        [{case: 401, req_for_after: rf, test_status: false, belongs_to_workspace: false},
          {value: u2.id}],
      ]
    tests.each do |testd, act|
      tl.info("test_data = #{testd} | action = #{act}", 'SetReqFor', sout: 1)

      act[:name] = 'set_request_for'
      act_on.itil_ticket.requested_for = rf.id

      re = RuleEngine::Action.new(act)
      rule.instance_variable_set('@action_changes', {})
      re.instance_variable_set('@external_attr', {rule: rule})

      User.any_instance.unstub(:belongs_to_workspace?)
      allow_any_instance_of(User).to receive(:belongs_to_workspace?).and_return(testd[:belongs_to_workspace])

      re.set_request_for(act_on)
      res = rule.instance_variable_get('@action_changes').try(:dig, :set_request_for, 0, :status)

      expect(res).to eq(testd[:test_status])
      if rf.id != testd[:req_for_after].id
        expect(act_on.itil_ticket.changes.key?('requested_for')).to be_truthy
        expect(act_on.itil_ticket.changes['requested_for']).to eq([rf.id, testd[:req_for_after].id])
      else
        expect(act_on.itil_ticket.changes.key?('requested_for')).not_to be_truthy
      end
    end
  end

  def ticket_info
    cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]
    file = fixture_file_upload('/attachment.txt', 'plain/text', :binary)
    params_hash = { email: email, cc_emails: cc_emails, description: description, subject: subject,
                    priority: 2, status: 3, type: 'Incident', source: 1, tags: tags,
                    due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601,
                    attachments: {resource: file, description:Faker::Lorem.characters(number: 10)},
                    requester_id: @agent.id
    }
    ticket = create_ticket(params_hash)
    ticket.attachments.build( content: fixture_file_upload('/index.jpeg', 'text/plain', :binary),
                              description: '', account_id: @account.id)
    ticket.save
    ticket
  end

  def ticket_without_attachment(options = {}, group = nil)
    options[:workspace_id] = Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id if options[:workspace_id].present? && !Account.current.workspaces.pluck(:display_id).include?(options[:workspace_id])
    cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]
    params_hash = { email: email, cc_emails: cc_emails, description: description, subject: subject,
                    priority: 2, status: 3, type: 'Incident', source: 1, tags: tags,
                    due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601,
                    requester_id: @agent.id
    }
    params_hash[:workspace_id] = options[:workspace_id]
    ticket = create_ticket(params_hash, group)
    ticket
  end
end
