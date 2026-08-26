# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::Email::IncomingEmailHandler do
  include EmailHelper
  include S3Helper
  include SolutionsHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include TicketHelper

  before_all do
    before_all_call
    @account.reload
    @account.technicians.first.make_current
  end

  before(:each) do
    @account.reload
    @account.make_current
    @ticket_size = @account.tickets.size
    @to_email = @account.email_configs.first.to_email
    @article_size = @account.solution_articles.size
    stub_s3_writes
    allow(CloudAdapter::Storage).to receive(:store).and_return(true)
  end

  after(:each) do
    @account.reload
    @account.make_current
    @article_size = @account.solution_articles.size
    clear_whitelist_attachment_extension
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

  def before_all_call
    @agent = add_agent_to_account(@account, {first_name: "Harry", last_name: "Potter", email: Faker::Internet.email, active: true})
    clear_email_config
  end

  describe "Create ticket" do

    it "with invalid attachment extensions" do
      whitelist_attachment_extension(['.pdf'])
      email = new_email({email_config: @to_email, attachments: 2})
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      expect(ticket.attachments.size).to eq 0
    end

    it "with valid attachment extensions" do
      whitelist_attachment_extension(['.txt'])
      email = new_email({email_config: @to_email, attachments: 2})
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      expect(ticket.attachments.size).to eq 2
    end

    it "with invalid attachment extension and attachment api enabled" do
      whitelist_attachment_extension(['.pdf'])
      email = new_email({email_config: @to_email, attachments: 1})
      email.merge!(x_attachment_api_enabled: true)
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      expect(ticket.attachments.size).to eq(0)
    end

    it "with attachments above 40 mb" do
      email = new_email({email_config: @to_email, attachments: 1, large: 1})
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      expect(ticket.attachments.size).to eq(0)
    end

    it "with invalid attachment extensions and add email to module" do
      whitelist_attachment_extension(['.pdf'])
      change = create_change
      email = new_email({email_config: @to_email, attachments: 2})
      email[:subject] = "[#CHN-#{change.display_id}]"
      email['references'] = ['private_note']
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      expect(change.notes.count).to eq(1)
      expect(change.notes.first.attachments.count).to eq(0)
    end

    it "with valid attachment extensions and add email to module" do
      whitelist_attachment_extension(['.txt'])
      change = create_change
      email = new_email({email_config: @to_email, attachments: 2})
      email[:subject] = "[#CHN-#{change.display_id}]"
      email['references'] = ['private_note']
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      expect(change.notes.count).to eq(1)
      expect(change.notes.first.attachments.count).to eq(2)
    end
  end

  describe "create article" do

    it "with invalid attachment extensions" do
      whitelist_attachment_extension(['.pdf'])
      email = new_email({email_config: @account.kbase_email, reply: @agent.user.email, attachments: 2})
      email[:from] = @agent.user.email
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      solution = Solution::Article.last
      solutions_incremented?(@article_size)
      expect(solution.attachments.size).to eq(0)
    end

    it "with valid attachment extensions" do
      whitelist_attachment_extension(['.txt'])
      email = new_email({email_config: @account.kbase_email, reply: @agent.user.email, attachments: 2})
      email[:from] = @agent.user.email
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      solution = Solution::Article.last
      solutions_incremented?(@article_size)
      expect(solution.attachments.size).to eq(2)
    end
  end
end
