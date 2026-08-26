# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::Email::IncomingEmailHandler do
  include EmailHelper
  include TicketHelper
  include EmailConfigsHelper
  include WorkspaceTestHelper

  describe 'MSP strategy based on email specs' do
    context 'when account is in MSP mode', account_mode: :msp do
      before do
        allow_any_instance_of(Workspace).to receive(:reply_to_based_tickets_enabled?).and_return(false)
      end

      context 'when workspace state is inactive' do
        it 'logs processing failure' do
          email_id = Faker::Internet.email
          allow_any_instance_of(Workspace).to receive(:inactive?).and_return(true)
          create_email_config({ workspace_id: Workspace.primary_workspace.display_id })
          email_config = Workspace.primary_workspace.primary_email_config
          email = new_email({ email_config: email_config.to_email, reply: email_id, from: email_id })
          described_class.new(email).perform
        end
      end

      describe 'when email is sent to global mailbox' do
        context 'when existing user sends email to global mailbox' do
          let(:user) { add_new_user(@account, {workspace_id: Workspace.primary_workspace.display_id}) }
          let(:from) { user.email }

          it 'resets context to existing users workspace' do
            global_email_config = create_global_email_config
            create_email_config({ workspace_id: Workspace.primary_workspace.display_id })

            email = new_email({ email_config: global_email_config.to_email, reply: from, from: from })
            obj = described_class.new(email)
            obj.perform
            expect(obj.reset_context).to eq(Workspace.primary_workspace)
            expect(obj.email_config.to_email).to eq(global_email_config.to_email)
          end

          # context 'when user exists without belonging to any workspace' do
          #   it 'resets context' do
          #     global_email_config = create_global_email_config
          #     create_email_config({ workspace_id: Workspace.primary_workspace.display_id })
          #
          #     email = new_email({ email_config: global_email_config.to_email, reply: from, from: from })
          #     obj = described_class.new(email)
          #     obj.perform
          #     expect(obj.reset_context).to be_truthy
          #     expect(obj.email_config.to_email).to eql(Workspace.primary_workspace.primary_email_config.to_email)
          #   end
          # end
        end

        context 'when new user sends email to global mailbox' do
          context 'when from email domain matches any of the existing permisible domain' do
            it 'resets context to that domain workspace' do
              global_email_config = create_global_email_config
              mars_ws = create_workspace({ name: "Mars @ #{Time.now.to_i}", primary: false })
              create_email_config({ workspace_id: mars_ws.display_id })
              create_permissible_domain(ws_id: mars_ws.display_id, domains: ['mars.com'])

              sender = 'new_user@mars.com'
              email = new_email({ email_config: global_email_config.to_email, reply: sender, from: sender })
              obj = described_class.new(email)
              obj.perform
              expect(obj.reset_context).to eq(mars_ws)
              expect(obj.email_config.to_email).to eql(global_email_config.to_email)
            end
          end

          context 'when user email domain does not match anything existing' do
            context 'when all workspace have permissible domain' do
              it 'resets context to catch all workspace' do
                global_email_config = create_global_email_config
                create_email_config({ workspace_id: Workspace.primary_workspace.display_id })
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:all_workspaces_have_permissible_domains?).and_return(true)

                sender = Faker::Internet.email
                email = new_email({ email_config: global_email_config.to_email, reply: sender, from: sender })
                obj = described_class.new(email)
                obj.perform
                expect(obj.reset_context).to eq(Workspace.primary_workspace)
                expect(obj.email_config.to_email).to eql(global_email_config.to_email)
              end
            end

            context 'when exactly one workspace without permissible domain' do
              it 'resets context to workspace without permissible domain' do
                global_email_config = create_global_email_config
                earth_ws = create_workspace({ name: "Earth @ #{Time.now.to_i}", primary: false })
                create_email_config({ workspace_id: earth_ws.display_id })
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:all_workspaces_have_permissible_domains?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(true)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain).and_return(earth_ws)

                sender = Faker::Internet.email
                email = new_email({ email_config: global_email_config.to_email, reply: sender, from: sender })
                obj = described_class.new(email)
                obj.perform
                expect(obj.reset_context).to eq(earth_ws)
                expect(obj.email_config.to_email).to eql(global_email_config.to_email)
              end
            end

            context 'when exactly one workspace without permissible domain and that workspace is inactive' do
              it 'resets context but does not process the request' do
                global_email_config = create_global_email_config
                earth_ws = create_workspace({ name: "Earth @ #{Time.now.to_i}", state: Workspace::WORKSPACE_STATE[:inactive] })
                create_email_config({ workspace_id: earth_ws.display_id })
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:all_workspaces_have_permissible_domains?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(true)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain).and_return(earth_ws)

                sender = Faker::Internet.email
                email = new_email({ email_config: global_email_config.to_email, reply: sender, from: sender })
                obj = described_class.new(email)
                obj.perform
                expect(obj.reset_context).to eq(earth_ws)
                expect(obj.email_config.to_email).to eql(global_email_config.to_email)
              end
            end

            context 'when more than one workspace without permissible domain' do
              it 'resets context to catch all workspace' do
                global_email_config = create_global_email_config
                create_email_config({ workspace_id: Workspace.primary_workspace.display_id })
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:all_workspaces_have_permissible_domains?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:more_than_one_workspace_without_permissible_domain?).and_return(true)

                sender = Faker::Internet.email
                email = new_email({ email_config: global_email_config.to_email, reply: sender, from: sender })
                obj = described_class.new(email)
                obj.perform
                expect(obj.reset_context).to eq(Workspace.primary_workspace)
                expect(obj.email_config.to_email).to eql(global_email_config.to_email)
              end
            end

            context 'when more than one workspace without permissible domain' do
              it 'resets context to catch all workspace' do
                global_email_config = create_global_email_config
                create_email_config({ workspace_id: Workspace.primary_workspace.display_id })
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:all_workspaces_have_permissible_domains?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:more_than_one_workspace_without_permissible_domain?).and_return(false)

                sender = Faker::Internet.email
                email = new_email({ email_config: global_email_config.to_email, reply: sender, from: sender })
                obj = described_class.new(email)
                obj.perform
              end
            end
          end
        end
      end

      describe 'when email is sent to local mailbox' do
        context 'when from email domain is in allowed set' do
          it 'process the request and creates ticket' do
            mars_ws = create_workspace({ name: "Mars @ #{Time.now.to_i}", primary: false })
            create_email_config({ workspace_id: mars_ws.display_id })
            create_permissible_domain(ws_id: mars_ws.display_id, domains: ['mars.com'])

            sender = 'new_user@mars.com'
            email = new_email({ email_config: mars_ws.primary_email_config.to_email, reply: sender, from: sender })
            obj = described_class.new(email)
            obj.perform
            mars_ws.clear_helpdesk_permissible_domains_from_cache
            expect(obj.send(:from_email_domain_in_allowed_set?, mars_ws)).to be_truthy
          end
        end

        context 'when from email domain is not present as part of permissible_domains of workspace' do
          it 'does not process the request and logs error message' do
            venus_ws = create_workspace({ name: "Venus @ #{Time.now.to_i}", primary: false })
            create_email_config({ workspace_id: venus_ws.display_id })
            create_permissible_domain(ws_id: venus_ws.display_id, domains: ['venus.com'])

            sender = 'new_user@venus1234.com'
            email = new_email({ email_config: venus_ws.primary_email_config.to_email, reply: sender, from: sender })
            obj = described_class.new(email)
            obj.perform
            expect(obj.send(:from_email_domain_in_allowed_set?, venus_ws)).to be_falsey
          end
        end

        context 'when existing user belonging to a workspace sends email to respective mailbox' do
          it 'process the request' do
            mars_ws = create_workspace({ name: "Mars @ #{Time.now.to_i}", primary: false })
            create_email_config({ workspace_id: mars_ws.display_id })
            create_permissible_domain(ws_id: mars_ws.display_id, domains: ['mars.com'])

            user = add_new_user(@account, { email: 'existing@mars.com', workspace_id: mars_ws.display_id })
            email = new_email({ email_config: mars_ws.primary_email_config.to_email, reply: user.email, from: user.email })
            obj = described_class.new(email)
            obj.perform
            expect(user.belongs_to_workspace?(mars_ws)).to be_truthy
          end
        end

        context 'when existing user belonging to a workspace sends email to different mailbox' do
          it 'does not process the request and logs error' do
            mars_ws = create_workspace({ name: "Mars @ #{Time.now.to_i}", primary: false })
            create_email_config({ workspace_id: mars_ws.display_id })
            create_permissible_domain(ws_id: mars_ws.display_id, domains: ['mars.com'])

            user = add_new_user(@account, { email: 'existing@mars.com', workspace_id: mars_ws.display_id })
            jupiter_ws = create_workspace({ name: "Jupiter @ #{Time.now.to_i}", primary: false })
            create_email_config({ workspace_id: jupiter_ws.display_id })
            email = new_email({ email_config: jupiter_ws.primary_email_config.to_email, reply: user.email, from: user.email })
            obj = described_class.new(email)
            obj.perform
            expect(user.belongs_to_workspace?(jupiter_ws)).to be_falsey
          end
        end
      end
    end
  end

  def create_global_email_config
    Account.current.email_configs.where(workspace_id: 1).destroy_all
    full_domain = Account.current.full_domain
    conf = Account.current.email_configs.new
    conf.to_email = "galaxy@#{full_domain}"
    conf.reply_email = "galaxy@#{full_domain}"
    conf.workspace_id = 1
    conf.save!
    conf
  end

  def create_workspace_domains(ws_id:, domains:)
    domains.each do |domain|
      domain_record = Account.current.helpdesk_permissible_domains.new
      domain_record.workspace_id = ws_id
      domain_record.domain = domain
      domain_record.save!
    end
  end

  def assign_users_to_workspace(ws_id: , user_ids:)
    user_ids.each do |user_id|
      WorkspaceUser.create(account_id: Account.current.id, workspace_id: ws_id, user_id: user_id)
    end
  end

  def create_permissible_domain(ws_id:, domains:)
    ws = Account.current.workspaces.find_by(display_id: ws_id)
    ws.helpdesk_permissible_domains.destroy_all
    ws.clear_helpdesk_permissible_domains_from_cache
    domains.each do |domain|
      domain_record = Account.current.helpdesk_permissible_domains.new
      domain_record.workspace_id = ws_id
      domain_record.domain = domain
      domain_record.save!
    end
  end
end
