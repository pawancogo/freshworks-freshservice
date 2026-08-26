require 'spec_helper'

RSpec.describe Helpdesk::Email::IncomingEmailHandler do
  include WorkspacesHelper
  include WorkspaceFormHelper
	include EmailHelper
	include S3Helper
	include SolutionsHelper
	include Itil::ApprovalHelper
	include Itil::ChangeHelper
	include TicketHelper
	include ClientHelper

	before_all do
		before_all_call
	end

	before(:each) do
		@account.reload
		@account.make_current
		@ticket_size = @account.tickets.size
		@note_size = @account.notes.size
		@article_size = @account.solution_articles.size
		@to_email = @account.email_configs.first.to_email
		stub_s3_writes
		Account.current.clear_workspace_form_from_cache
	end

	after(:each) do
		@account.reload
		@account.make_current
		@ticket_size = @account.tickets.size
		@note_size = @account.notes.size
		@article_size = @account.solution_articles.size
	end

	after(:all) do
		restore_default_feature("reply_to_based_tickets")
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

	#All exception handling has been left out except attachment

	#All attachment related tests have been commented out.
	#In order to test spec on attachments please place a test file in spec/fixtures/files
	#Then change the attachment name in the test clause and then run the tests.
	#When checking for attachments please check for those above 25MB too.
	#Also check S3.yml and change the test credentials to that in staging.

  describe "Restricted helpdesk Negative tests" do

    before_all do
      @account.features.restricted_helpdesk.create
    end

    it "Should not create ticket for invalid requester email" do
      from = "user@restrictedhelpdesk.com"
      email = new_email({email_config: @to_email, reply: "", from: from})
      Helpdesk::Email::IncomingEmailHandler.new(email).perform

      @account.tickets.size.should eql @ticket_size
    end

    it "Should not create ticket for invalid reply-to based requester" do
      email_id = "user@restrictedhelpdesk.com"
      email = new_email({email_config: @to_email, reply: email_id})
      Helpdesk::Email::IncomingEmailHandler.new(email).perform

      @account.reload
      @account.tickets.size.should eql @ticket_size
    end
  end

  describe "Restricted helpdesk positive tests" do

    before_all do
      @account.features.restricted_helpdesk.create
    end

    it "Should create ticket for valid requester email, which is present in permissible domains" do
      @account.helpdesk_permissible_domains.create(:domain => "restrictedhelpdesk.com")
      from = "user1@restrictedhelpdesk.com"
      email = new_email({email_config: @to_email, reply: "", from: from})
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket_incremented?(@ticket_size)
      @account.helpdesk_permissible_domains.where(:domain => "restrictedhelpdesk.com").delete_all
    end

    it "Should create ticket for existing contact" do
      user = add_new_user(@account, {:email => "user2@restrictedhelpdesktest.com"})
      from = user.email
      email = new_email({email_config: @to_email, reply: "", from: from})
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket_incremented?(@ticket_size)
    end

  end

	describe "Create ticket" do
		it "Reply-To Based requester" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, reply: email_id, from: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket_incremented?(@ticket_size)
			@account.tickets.last.requester.email.downcase.should eql email_id.downcase
  	end

  	it "From Based requester" do
			email = new_email({email_config: @to_email, reply: ""})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			@account.tickets.last.requester.email.downcase.should eql email[:from].downcase
  	end

  	it "with multiple reply_to emails without the feature" do
  		@account.features.reply_to_based_tickets.destroy
			a = []
			5.times do
				a << Faker::Internet.email
			end
			email = new_email({email_config: @to_email, reply: a.join(", ")})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			@account.tickets.last.requester.email.downcase.should eql email[:from]
			ticket.cc_email_hash[:cc_emails].should_not include(*a[1..-1])
  		@account.features.reply_to_based_tickets.create
  	end

  	it "non Reply_to based" do
  		email = new_email({email_config: @to_email})
  		@account.features.reply_to_based_tickets.destroy
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
  		@account.tickets.last.requester.email.downcase.should eql email[:from].downcase
			@account.features.reply_to_based_tickets.create
			@account.reload
		end

		it "with kbase in cc by requester" do
			email = new_email({email_config: @to_email, include_cc: @account.kbase_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			@account.solution_articles.size.should eql @article_size
		end

		it "by agent with kbase in cc" do
			email = new_email({email_config: @to_email, include_cc: @account.kbase_email, reply: @agent.user.email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			@account.reload
			ticket_incremented?(@ticket_size)
			@account.solution_articles.size.should eql @article_size
		end

		it "with attachments" do
			email = new_email({email_config: @to_email, attachments: 1})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.attachments.size.should eql 1
		end

		it "with inline attachments" do
			email = new_email({email_config: @to_email, attachments: 1, inline: 1})
			email[:html] = email[:html] + "<img src=\"#{content_id}\" alt=\"Inline image 1\"><br>"
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.attachments.size.should eql 1
		end

		it "with attachments above 40 mb" do
			email = new_email({email_config: @to_email, attachments: 1, large: 1})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.attachments.size.should eql 0
		end

		it "forwarded from agent" do
			email = new_email({email_config: @to_email, reply: @agent.user.email})
			email[:text] = add_forward_content+email[:text]
			email[:html] = add_forward_content+email[:html]
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.requester.email.should_not eql @agent.user.email
		end

		it "with plain text" do
			email = new_email({email_config: @to_email})
			email[:html] = ""
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
		end

		it "with only html" do
			email = new_email({email_config: @to_email})
			email.delete(:text)
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
		end

		it "with charset" do
			email = new_email({email_config: @to_email})
			email[:charsets] = charset_hash
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
		end

		it "with different charset" do
			email = new_email({email_config: @to_email})
			email[:charsets] = charset_hash(1)
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
		end

		it "from blocked user" do
			user1 = add_new_user(@account, {:blocked => true})
			email = new_email({email_config: @to_email, from: user1.email, reply: user1.email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			@account.tickets.size.should eql @ticket_size
		end

		it 'should rejet duplicate email ticket creation - concurrency' do
			email = new_email({email_config: @to_email})
			allow_any_instance_of(Account).to receive(:esm_ws_email_collab_v1?).and_return(false)
			allow_any_instance_of(described_class).to receive(:duplicate_email_account_context?).and_return(false, true)
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			@account.tickets.size.should eql @ticket_size
		end

		it "from deleted user" do
			user1 = add_new_user(@account, {:deleted => true})
			email = new_email({email_config: @to_email, from: user1.email, reply: user1.email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.spam.should eql true
		end

    it "with email commands" do
      email = new_email({email_config: @to_email, from: @agent.user.email, reply: @agent.user.email})
      email[:from] = @agent.user.email
      email[:text] = %(\n#{@account.email_cmds_delimeter} "priority":"medium" #{@account.email_cmds_delimeter} \n) + email[:text]
      email[:html] = %(\n#{@account.email_cmds_delimeter} "priority":"medium" #{@account.email_cmds_delimeter} \n) + email[:html]
      Helpdesk::Email::IncomingEmailHandler.new(email).perform
      ticket = @account.tickets.last
      ticket_incremented?(@ticket_size)
      ticket.priority.should eql 1
    end

		it "with unknown email_config" do
			email = new_email({email_config: "abcde234fg@localhost.freshpo.com"})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			@account.reload
			@account.tickets.size.should eql @ticket_size
		end

		it "with unknown and actual email_config" do
			email = new_email({email_config: "abcde234fg@localhost.freshpo.com", another_config: @to_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			@account.reload
			@account.tickets.size.should eql @ticket_size
		end

		it "with an additional TO email" do
			new_to_email = Faker::Internet.email
			email = new_email({email_config: @to_email, include_to: new_to_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket_incremented?(@ticket_size)
			@account.tickets.last.to_emails.select{|email_id| email_id.include?(new_to_email.downcase) }.should_not be_empty
		end

		it "with no envelope" do
			email = new_email({email_config: @to_email})
			email.delete(:envelope)
			email[:to] = "support <#{@to_email}>"
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket_incremented?(@ticket_size)
		end

		it "from auto responders" do
			email = new_email({email_config: @to_email, auto: true})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket_incremented?(@ticket_size)
			recent_ticket = @account.tickets.last
			recent_ticket.skip_notification.should eql true
		end

		it "with cc email" do
			cc_email = Faker::Internet.email
			email = new_email({email_config: @to_email, include_cc: cc_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket_incremented?(@ticket_size)
			recent_ticket = @account.tickets.last
			recent_ticket.cc_email_hash[:reply_cc].should eql recent_ticket.cc_email_hash[:cc_emails]
		end

		it "from email_config to kbase" do
			email = new_email({email_config: @account.kbase_email, from: @agent.user.email, reply: @account.primary_email_config.reply_email, include_cc: @account.kbase_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			solutions_incremented?(@article_size)
		end

		it "should reject duplicate kbase article creation via email" do
			email = new_email({email_config: @account.kbase_email, reply: @account.primary_email_config.reply_email})
			allow_any_instance_of(described_class).to receive(:duplicate_email_account_context?).and_return(true)
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			@account.reload
			expect(@account.solution_articles.size).to(eq(@article_size))
		end

		it "should reject duplicate kbase article creation via email - concurrency" do
			email = new_email({email_config: @account.kbase_email, reply: @account.primary_email_config.reply_email})
			allow_any_instance_of(described_class).to receive(:duplicate_email_account_context?).and_return(false, true)
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			@account.reload
			expect(@account.solution_articles.size).to(eq(@article_size))
		end

		it "with invalid attachment extensions" do
			whitelist_attachment_extension(['.pdf'])
			email = new_email({email_config: @to_email, attachments: 2})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			expect(ticket.attachments.size).to eq 0
		ensure
			clear_whitelist_attachment_extension
		end

		it "with valid attachment extensions" do
			whitelist_attachment_extension(['.txt'])
			email = new_email({email_config: @to_email, attachments: 2})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			expect(ticket.attachments.size).to eq 2
		ensure
			clear_whitelist_attachment_extension
		end

		it "with invalid attachment extension and attachment api enabled" do
			whitelist_attachment_extension(['.pdf'])
			email = new_email({email_config: @to_email, attachments: 1})
			email.merge!(x_attachment_api_enabled: true)
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			ticket.attachments.size.should eql 0
		ensure
			clear_whitelist_attachment_extension
		end

		describe 'ESM scenarios for email ticket creation' do

			it "Reply-To Based requester esm" do
				email_id = Faker::Internet.email
				@primary_ws = Workspace.primary_workspace
				email_config = @account.email_configs.first
				email_config.workspace_id = @primary_ws.display_id
				email_config.save!
				email = new_email({email_config: email_config.to_email, reply: email_id, from: email_id})
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				@account.tickets.last.requester.email.downcase.should eql email_id.downcase
				@account.tickets.last.workspace.should eql @primary_ws
				email_config.workspace_id = nil
				email_config.save!
			end

			it "spam ticket" do

				email_id = Faker::Internet.email
				@primary_ws = Workspace.primary_workspace
				email_config = @account.email_configs.first
				email_config.workspace_id = @primary_ws.display_id
				email_config.save!
				email = new_email({email_config: email_config.to_email, reply: email_id, from: email_id})
				email[:spam_done] = 'true'
				email[:spam_info] = {is_spam: true}.to_json
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				@primary_ws.update_preferences(:email_spam_enabled, true)
				email = new_email({email_config: email_config.to_email, reply: email_id, from: email_id})
				email[:spam_done] = 'true'
				email[:spam_info] = {is_spam: true}.to_json
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				email_config.workspace_id = nil
				email_config.save!

			end

			it "invalid email ticket" do

				email_id = Faker::Internet.email
				to_email = "#{Faker::Name.name}@#{@account.full_domain}"
				email = new_email({email_config: to_email, reply: email_id, from: email_id})
				Helpdesk::Email::IncomingEmailHandler.new(email).perform

			end

			it "archived workspace" do

				email_id = Faker::Internet.email
				@account.workspaces.create({ name: 'HR', account_id: @account.id, display_id: 3, state: Workspace::WORKSPACE_STATE[:active], template_type: 2 })
				@hr_ws = @account.workspaces.find_by(display_id: 3)
				email_config = @account.email_configs.first
				email_config.workspace_id = @hr_ws.display_id
				email_config.save!
				email = new_email({email_config: email_config.to_email, reply: email_id, from: email_id})
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				@hr_ws.state = Workspace::WORKSPACE_STATE[:archived]
				@hr_ws.save!
				email = new_email({email_config: email_config.to_email, reply: email_id, from: email_id})
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				email_config.workspace_id = nil
				email_config.save!

			end

		end

		describe 'Create ticket via MSP mode', account_mode: :msp do
			let(:client_with_domain) { create_client(primary: false) }
			let(:email) {  new_email({ email_config: @to_email, reply: @agent.email, from: @agent.email }) }

			context 'email forward with user workspace' do
				let(:requester) { add_new_user(@account, {workspace_id: client_with_domain.display_id}) }
				before do
					email[:text] = add_forward_content(requester.email) + email[:text]
					email[:html] = add_forward_content(requester.email) + email[:html]
				end

				it "forwarded from agent msp mode" do
					Helpdesk::Email::IncomingEmailHandler.new(email).perform
					ticket = Account.current.tickets.last
					ticket.workspace_id.should eql client_with_domain.display_id
				end
			end

			context 'email forward with no user workspace' do
				let(:requester) { add_new_user(@account) }
				before do
					email[:text] = add_forward_content(requester.email) + email[:text]
					email[:html] = add_forward_content(requester.email) + email[:html]
				end

				it "forwarded from agent msp mode" do
					Helpdesk::Email::IncomingEmailHandler.new(email).perform
					ticket = Account.current.tickets.last
					ticket.workspace_id.should eql Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
				end
			end
		end
	end

	describe "Create article" do

    before_all do
      before_all_call
    end

		it "once by email" do
			email = new_email({email_config: @account.kbase_email, reply: @agent.user.email})
			email[:from] = @agent.user.email
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			solutions_incremented?(@article_size)
		end

		it "article failure - non agent" do
			email = new_email({email_config: @account.kbase_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			@account.reload
			@account.solution_articles.size.should eql @article_size
		end

		it "with inline attachments" do
			email = new_email({email_config: @account.kbase_email, reply: @agent.user.email, attachments: 1, inline: 1})
			email[:html] = email[:html] + "<img src=\"#{content_id}\" alt=\"Inline image 1\"><br>"
			email[:from] = @agent.user.email
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			solution = Solution::Article.last
			solutions_incremented?(@article_size)
			solution.attachments.size.should eql 1
		end
	end

  describe '#create article', account_mode: :msp do
    before_all do
      clear_email_config
      restore_default_feature("reply_to_based_tickets")
    end

    context 'when account mode is MSP' do
      let!(:article_size) { @account.solution_articles.size }

      context 'when non agent sends an email to kbase email' do
        let(:email) { new_email({email_config: @account.kbase_email, from: user.email}) }
        let(:user) { add_new_user(@account) }

        it "should not create article" do
          Helpdesk::Email::IncomingEmailHandler.new(email).perform
          expect(@account.reload.solution_articles.size).to eq(article_size)
        end
      end

      context 'when agent sends an email to kbase email' do
        let(:email) { new_email({email_config: @account.kbase_email, reply: @agent.email, from: @agent.email}) }

        it "should create article" do
          Helpdesk::Email::IncomingEmailHandler.new(email).perform
          solutions_incremented?(article_size)
        end
      end

      context 'when agent sends an email to kbase email with attachments' do
        let(:email) { new_email({email_config: @account.kbase_email, reply: @agent.email, attachments: 1, inline: 1, from: @agent.email}) }

        it "should create article with inline attachments" do
          email[:html] = email[:html] + "<img src=\"#{content_id}\" alt=\"Inline image 1\"><br>"
          Helpdesk::Email::IncomingEmailHandler.new(email).perform
          solution = Solution::Article.last
          solutions_incremented?(article_size)
          expect(solution.attachments.size).to eq(1)
        end
      end
    end
  end

	describe "Create Note" do

    before_all do
      before_all_call
    end

		it "by ticket id" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			another = new_email({email_config: @to_email, from: email_id, reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:subject] = another[:subject]+" [##{ticket.human_display_id}]"
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.last.notable.id.should eql ticket.id
		end

		it "with attachments above 25 mb ticket id" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			another = new_email({email_config: @to_email, from: email_id, attachments: 1, large: 1, reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:subject] = another[:subject]+" [##{ticket.human_display_id}]"
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.last.notable.id.should eql ticket.id
			@account.notes.last.attachments.size.should eql 0
		end

		it "by blocked user" do
			user1 = add_new_user(@account)
			email = new_email({email_config: @to_email, from: user1.email, reply: user1.email})
			another = new_email({email_config: @to_email, from: user1.email, reply: user1.email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			user1.blocked = true
			user1.save
			another[:subject] = another[:subject]+" [##{ticket.display_id}]"
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
		end

		it "with email_commands" do
			email = new_email({email_config: @to_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another = new_email({email_config: @to_email, from: @agent.user.email, reply: @agent.user.email})
			another[:subject] = another[:subject]+" [##{ticket.human_display_id}]"
			another[:from] = @agent.user.email
			another[:text] = %(\n#{@account.email_cmds_delimeter} "priority":"medium" #{@account.email_cmds_delimeter} \n) + email[:text]
			another[:html] = %(\n#{@account.email_cmds_delimeter} "priority":"medium" #{@account.email_cmds_delimeter} \n) + email[:html]
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket = @account.tickets.last
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.priority.should eql 1
		end

		it "by span" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			another = new_email({email_config: @to_email, from: email_id, reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:html] = another[:html]+" #{span_gen(ticket.display_id)} "+another[:html]
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.size.should eql 1
		end

		it "by style span" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			another = new_email({email_config: @to_email, from: email_id, reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:html] = another[:html]+" #{style_span_gen(ticket.display_id)} "+another[:html]
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.size.should eql 1
		end

		it "by header" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			another = new_email({email_config: @to_email, from: email_id, m_id: get_m_id(email[:headers]), reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.size.should eql 1
		end

		it "should reject duplicate note addition - concurrency" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			another = new_email({email_config: @to_email, from: email_id, m_id: get_m_id(email[:headers]), reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			allow_any_instance_of(Account).to receive(:esm_ws_email_collab_v1?).and_return(false)
			allow_any_instance_of(described_class).to receive(:duplicate_email_account_context?).and_return(false, true)
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket.notes.size.should eql 0
		end

		it "from cc" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, include_cc: email_id})
			another = new_email({email_config: @to_email, from: email_id, reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:html] = another[:html]+" #{span_gen(ticket.display_id)} "+another[:html]
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.size.should eql 1
		end


		it "from to" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, include_to: email_id})
			another = new_email({email_config: @to_email, from: email_id, reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:html] = another[:html]+" #{span_gen(ticket.display_id)} "+another[:html]
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.size.should eql 1
		end

		it "by agent" do
			email_id = @agent.user.email
			email = new_email({email_config: @to_email, from: email_id, include_cc: email_id})
			another = new_email({email_config: @to_email, from: email_id, reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:html] = another[:html]+" #{span_gen(ticket.display_id)} "+another[:html]
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.size.should eql 1
		end

		it "with quoted text" do
			email_id = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, include_cc: email_id})
			another = new_email({email_config: @to_email, from: email_id, reply: email_id})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:html] = another[:html]+"----original message----"+another[:html]+" #{span_gen(ticket.display_id)} "
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.size.should eql 1
		end

		it "for ticket without CC" do
			email = new_email({email_config: @to_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.first
			notes_count = ticket.notes.count
			@account.tickets.update_all(:cc_email => nil)
			another = new_email({email_config: @to_email, from: @agent.user.email, reply: @agent.user.email})
			another[:subject] = another[:subject]+" [##{ticket.human_display_id}]"
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.count.should eql notes_count+1
		end

		it "as reply with new CC emails" do
			email_id = Faker::Internet.email
			new_to_email = Faker::Internet.email
			email = new_email({email_config: @to_email, include_cc: email_id})
			first_reply = new_email({email_config: @to_email,from: email_id,  reply: email_id, include_cc: new_to_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			first_reply[:subject] = first_reply[:subject]+" [##{ticket.human_display_id}]"
			Helpdesk::Email::IncomingEmailHandler.new(first_reply).perform
			ticket_incremented?(@ticket_size)
			@account.tickets.last.cc_email_hash[:cc_emails].should include (new_to_email)
			@account.tickets.last.cc_email_hash[:reply_cc].should include (new_to_email)
		end

		it "as reply from a CC email" do
			email_id = Faker::Internet.email
			new_to_email = Faker::Internet.email
			email = new_email({email_config: @to_email, include_cc: email_id})
			first_reply = new_email({email_config: @to_email, from: email_id, reply: email_id, include_cc: new_to_email})
			second_reply = new_email({email_config: @to_email, from: new_to_email, reply: new_to_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			first_reply[:subject] = first_reply[:subject]+" [##{ticket.human_display_id}]"
			second_reply[:subject] = second_reply[:subject]+" [##{ticket.human_display_id}]"
			Helpdesk::Email::IncomingEmailHandler.new(first_reply).perform
			Helpdesk::Email::IncomingEmailHandler.new(second_reply).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+2
			ticket.notes.size.should eql 2
		end

		it "by secondary email" do
			@key_state = mue_key_state(@account)
    		enable_mue_key(@account)
    		@account.reload
    		@account.features.reload
    		@user1 = add_user_with_multiple_emails(@account, 2)
			email_id = @user1.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			another = new_email({email_config: @to_email, from: email_id, reply: @user1.user_emails.last.email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			another[:html] = another[:html]+" #{span_gen(ticket.display_id)} "+another[:html]
			Helpdesk::Email::IncomingEmailHandler.new(another).perform
			ticket_incremented?(@ticket_size)
			@account.notes.size.should eql @note_size+1
			ticket.notes.size.should eql 1
			disable_mue_key(@account) unless @key_state
		end

		it "with cc removed from reply" do
			email_id = Faker::Internet.email
			cc_email = Faker::Internet.email
			new_cc_email = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			first_reply = new_email({email_config: @to_email, from: email_id, reply: email_id, include_cc: cc_email})
			second_reply = new_email({email_config: @to_email, from: email_id, reply: email_id, include_cc: new_cc_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			first_reply[:subject] = first_reply[:subject]+" [##{ticket.human_display_id}]"
			second_reply[:subject] = second_reply[:subject]+" [##{ticket.human_display_id}]"
			Helpdesk::Email::IncomingEmailHandler.new(first_reply).perform
			Helpdesk::Email::IncomingEmailHandler.new(second_reply).perform
			ticket_incremented?(@ticket_size)
			latest_ticket = @account.tickets.last
			latest_ticket.cc_email_hash[:reply_cc].should include new_cc_email
			latest_ticket.cc_email_hash[:reply_cc].should_not include cc_email
		end

		it "with Ticket cc present in reply cc when he replies" do
			email_id = Faker::Internet.email
			cc_email = Faker::Internet.email
			new_cc_email = Faker::Internet.email
			email = new_email({email_config: @to_email, from: email_id, reply: email_id})
			first_reply = new_email({email_config: @to_email, reply: email_id, from: email_id, include_cc: cc_email})
			second_reply = new_email({email_config: @to_email, reply: cc_email, from: email_id, include_cc: new_cc_email})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			ticket = @account.tickets.last
			first_reply[:subject] = first_reply[:subject]+" [##{ticket.human_display_id}]"
			second_reply[:subject] = second_reply[:subject]+" [##{ticket.human_display_id}]"
			Helpdesk::Email::IncomingEmailHandler.new(first_reply).perform
			Helpdesk::Email::IncomingEmailHandler.new(second_reply).perform
			ticket_incremented?(@ticket_size)
			latest_ticket = @account.tickets.last
			latest_ticket.cc_email_hash[:reply_cc].should include new_cc_email
		end

		it "should skip survey params" do
			email_id = Faker::Internet.email
		    email_params = new_email_survey({email_config: @to_email, reply: email_id})
		    first_reply_withsurvey = new_email({email_config: @to_email, reply: email_id})
		    Helpdesk::Email::IncomingEmailHandler.new(email_params).perform
		    ticket = @account.tickets.last

		    @ticket = @account.tickets.find_by(subject: email_params[:subject])
		    first_reply_withsurvey[:subject] = first_reply_withsurvey[:subject]+" [##{ticket.display_id}]"
		    Helpdesk::Email::IncomingEmailHandler.new(first_reply_withsurvey).perform
		    latest_ticket = @account.tickets.last
		    if @account.notes.last.notable.id == latest_ticket.id
		    	@note= @account.notes.last
		    	@note.note_body.body_html.should_not =~ /freshdesk_satisfaction_survey/
		    end
		end

	end

  describe "Tests parse email method" do

    let(:mail_handler) { Helpdesk::Email::IncomingEmailHandler.new({}) }

    it 'handle nil case' do
      resp = mail_handler.send(:parse_email, nil)
      resp_addon = mail_handler.send(:parse_with_improved_regex, nil)
      expect(resp[:name]).to eql('')
      expect(resp[:email]).to be(nil)
      expect(resp[:domain]).to be(nil)
      expect(resp_addon[:name]).to eql('')
      expect(resp_addon[:email]).to be(nil)
    end

    it 'handle email alone case' do
      from = 'sample@freshworks.com'
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      expect(resp[:name]).to eql('')
      expect(resp[:email]).to eql('sample@freshworks.com')
      expect(resp[:domain]).to eql('freshworks.com')
      expect(resp_addon[:name]).to eql('')
      expect(resp_addon[:email]).to eql('sample@freshworks.com')
    end

    it 'handle email with angle brackets case' do
      from = '<sample@freshworks.com>'
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      expect(resp[:name]).to eql('')
      expect(resp[:email]).to eql('sample@freshworks.com')
      expect(resp[:domain]).to eql('freshworks.com')
      expect(resp_addon[:name]).to eql('')
      expect(resp_addon[:email]).to eql('sample@freshworks.com')
    end

    it 'handle email with name case' do
      from = 'Help, Support <help.support@freshworks.com>'
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      expect(resp[:name]).to eql('Help, Support')
      expect(resp[:email]).to eql('help.support@freshworks.com')
      expect(resp[:domain]).to eql('freshworks.com')
      expect(resp_addon[:name]).to eql('Help, Support')
      expect(resp_addon[:email]).to eql('help.support@freshworks.com')
    end

    it 'handle spoof email case' do
      from = 'mibrahim@freshworks.com <spoofmail@example.com>'
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      expect(resp[:name]).to eql('mibrahim@freshworks.com')
      expect(resp[:email]).to eql('spoofmail@example.com')
      expect(resp[:domain]).to eql('example.com')
      expect(resp_addon[:name]).to eql('mibrahim@freshworks.com')
      expect(resp_addon[:email]).to eql('spoofmail@example.com')
    end

    # Negative test case - I think from the email client we can't send the email with invalid email id
    it 'handle spoof with invalid email case' do
      from = 'help@freshworks.com <invalid.email@@@example.com>'
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      expect(resp[:name]).to eql('help@freshworks.com')
      expect(resp[:email]).to eql('help@freshworks.com') # it's return the name as valid email id
      expect(resp[:domain]).to eql('freshworks.com')
      expect(resp_addon[:name]).to eql('help@freshworks.com')
      expect(resp_addon[:email]).to eql('help@freshworks.com')
    end

    it 'handle do not reply email case' do
      from = "\"Freshservice by Freshworks (Do Not Reply)\" <donotreply@freshworks.com>"
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      expect(resp[:name]).to eql('Freshservice by Freshworks (Do Not Reply)')
      expect(resp[:email]).to eql('donotreply@freshworks.com')
      expect(resp[:domain]).to eql('freshworks.com')
      expect(resp_addon[:name]).to eql('Freshservice by Freshworks (Do Not Reply)')
      expect(resp_addon[:email]).to eql('donotreply@freshworks.com')
    end

    it 'handle mutiple emails case' do
      from = 'sample1@freshworks.com,sample2@freshworks.com,sample3@freshworks.com'
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      expect(resp[:name]).to eql('')
      expect(resp[:email]).to eql('sample1@freshworks.com')
      expect(resp[:domain]).to eql('freshworks.com')
      expect(resp_addon[:name]).to eql('')
      expect(resp_addon[:email]).to eql('sample1@freshworks.com')
    end

    it 'handle invalid email case' do
      from = 'Help, Support <help.support@@@freshworks.com>'
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      expect(resp[:name]).to eql('Help, Support')
      expect(resp[:email]).to eql('help.support@@@freshworks.com')
      expect(resp[:domain]).to eql('@@freshworks.com')
      expect(resp_addon[:name]).to eql('Help, Support')
      expect(resp_addon[:email]).to eql('help.support@@@freshworks.com')
    end

    it 'handle complex quoted display name with embedded email' do
      from = '"Goeran Westerberg <goran@rusta.com>" <ceofficeipadnote@gmail.com>'
      resp = mail_handler.send(:parse_email, from)
      resp_addon = mail_handler.send(:parse_with_improved_regex, from)
      # parse_email (old regex) extracts wrong email due to non-greedy matching
      expect(resp[:email]).to eql('goran@rusta.com')
      # parse_with_improved_regex (new regex) extracts correct email
      expect(resp_addon[:name]).to eql('Goeran Westerberg <goran@rusta.com>')
      expect(resp_addon[:email]).to eql('ceofficeipadnote@gmail.com')
    end
  end

  describe 'Tests parse_from_email method with er_parse_with_improved_regex feature flag' do
    let(:workspace) { double('Workspace', reply_to_based_tickets_enabled?: false) }

    context 'when er_parse_with_improved_regex feature is enabled' do
      before do
        allow(@account).to receive(:er_parse_with_improved_regex?).and_return(true)
      end

      it 'correctly extracts email from complex quoted display name with embedded email' do
        from = '"Goeran Westerberg <goran@rusta.com>" <ceofficeipadnote@gmail.com>'
        mail_handler = Helpdesk::Email::IncomingEmailHandler.new({ from: from })
        result = mail_handler.send(:parse_from_email, @account, workspace)
        # With improved regex, the correct email is extracted
        expect(result[:email]).to eql('ceofficeipadnote@gmail.com')
        expect(result[:name]).to eql('Goeran Westerberg <goran@rusta.com>')
      end
    end

    context 'when er_parse_with_improved_regex feature is disabled' do
      before do
        allow(@account).to receive(:er_parse_with_improved_regex?).and_return(false)
      end
      it 'extracts wrong email from complex quoted display name with embedded email due to non-greedy matching' do
        from = '"Goeran Westerberg <goran@rusta.com>" <ceofficeipadnote@gmail.com>'
        mail_handler = Helpdesk::Email::IncomingEmailHandler.new({ from: from })
        result = mail_handler.send(:parse_from_email, @account, workspace)
        expect(result[:email]).to eql('goran@rusta.com')
      end
    end
  end

  def before_all_call
  	@account.make_current
  	@account.workspace_form || create_workspace_form
    @agent = add_agent_to_account(@account, {:first_name => "Harry", :last_name => "Potter", :email => Faker::Internet.email, :active => true})
		clear_email_config
		# @comp = create_company
		restore_default_feature("reply_to_based_tickets")
  end

	describe 'Test cases for Email via approval' do
		before(:each) do
			@delegatee_test_user = add_test_agent(@account)
			allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
			@change = create_change
			@approval_obj = create_approval({ approvable: @change, member_id: @agent.user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], delegatee_id: @delegatee_test_user.id })
		end

		[:old_approval_reply_algo, :new_approval_token_algo].each do |approval_reply_algo|

			it "should not approve the approval when third person replies with the Approve keyword and algo type is #{approval_reply_algo}" do
				unaccessible_user = add_test_agent(@account)
				Helpdesk::Email::IncomingEmailHandler.new(get_approval_reply_email(unaccessible_user, :approve, approval_reply_algo)).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
			end

			it "should approve the approval when delegatee replies with the Approve keyword and algo type is #{approval_reply_algo}" do
				allow_any_instance_of(described_class).to receive(:can_be_approved_or_rejected?).and_return(true)
				Helpdesk::Email::IncomingEmailHandler.new(get_approval_reply_email(@delegatee_test_user, :approve, approval_reply_algo)).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
			end

			it "should approve the approval when approver replies with the Approve keyword and algo type is #{approval_reply_algo}" do
				allow_any_instance_of(described_class).to receive(:can_be_approved_or_rejected?).and_return(true)
				Helpdesk::Email::IncomingEmailHandler.new(get_approval_reply_email(@agent, :approve, approval_reply_algo)).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
			end

			it "should reject the approval when approver replies with the Reject keyword with remarks and algo type is #{approval_reply_algo}" do
				allow_any_instance_of(described_class).to receive(:can_be_approved_or_rejected?).and_return(true)
				remark = 'test remark'
				Helpdesk::Email::IncomingEmailHandler.new(get_approval_reply_email(@agent, :reject, approval_reply_algo, remark)).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
				expect(@approval_obj.remark.first[1].strip).to eq remark
			end

			it "should not reject the approval when approver rejects without remarks and algo type is #{approval_reply_algo}" do
				Helpdesk::Email::IncomingEmailHandler.new(get_approval_reply_email(@agent, :reject, approval_reply_algo)).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
			end
		end

		context 'negative test cases when for approval via email button' do

			it 'should not approve when html body is blank' do
				email = get_approval_reply_email(@agent, :approve, :new_approval_token_algo)
				email[:text] = email[:html] = ''
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
			end

			it 'should not reject when remarks delimiter is not found' do
				email = get_approval_reply_email(@agent, :reject, :new_approval_token_algo)
				email[:text].gsub!('***---', '')
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
			end

			it 'should not approve when start delimiter of token is not found' do
				email = get_approval_reply_email(@agent, :approve, :new_approval_token_algo)
				email[:html].gsub!('[[TID]]:', '')
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
			end

			it 'should not approve when end delimiter of token is not found' do
				email = get_approval_reply_email(@agent, :approve, :new_approval_token_algo)
				email[:html].gsub!(':[[TID]]', '')
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
			end

			it 'should not approve when account id inside token does not match with current account id' do
				payload = [@approval_obj.reload.id, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], (Account.current.id + 1)]
				allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token_with_action).and_return(JWT.encode(payload, Helpdesk::SECRET_2))
				Helpdesk::Email::IncomingEmailHandler.new(get_approval_reply_email(@agent, :approve, :new_approval_token_algo)).perform
				expect(@approval_obj.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
			end

			it 'should not break code when approval object is not found when approver approves' do
				email = get_approval_reply_email(@agent, :approve, :new_approval_token_algo)
				@approval_obj.destroy
				Helpdesk::Email::IncomingEmailHandler.new(email).perform
				expect(@change.reload.approvals.size).to be 0
			end
		end
	end

	describe 'Email processing for multi workspace collaboration' do
		before do
			allow(Account).to receive(:current).and_return(Account.current)
			allow(Account.current).to receive(:esm_ws_email_collab_v1?).and_return(true)
			@primary_ws = Workspace.primary_workspace
			@secondary_ws = create_workspace(name: 'HR')
			primary_name = Faker::Name.first_name
			secondary_name = Faker::Name.first_name
			domain = Faker::Internet.domain_word
			@primary_email_config = FactoryBot.build(:email_config, to_email: "#{domain}com#{primary_name}@#{@account.full_domain}", reply_email: "#{primary_name}@#{domain}.com", account_id: @account.id, active: true, workspace_id: @primary_ws.display_id)
			@secondary_email_config = FactoryBot.build(:email_config, to_email: "#{domain}com#{secondary_name}@#{@account.full_domain}", reply_email: "#{secondary_name}@#{domain}.com", account_id: @account.id, active: true, workspace_id: @secondary_ws.display_id)
			EmailConfig.upsert(@primary_email_config.attributes)
			EmailConfig.upsert(@secondary_email_config.attributes)
		end

		it 'appends a note to the existing ticket when a reply is sent to the same recipient address' do
			allow(@account).to receive(:msp?).and_return(false)
			email1 = new_email({email_config: @primary_email_config.to_email, reply: @primary_email_config.reply_email, from: from})
			email2 = new_email({email_config: @secondary_email_config.to_email, reply: @secondary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(email1).perform
			Helpdesk::Email::IncomingEmailHandler.new(email2).perform
			reply_email1 = new_email({email_config:@primary_email_config.to_email , m_id: get_m_id(email1[:headers]), reply:  @primary_email_config.reply_email, from: from})
			reply_email2 = new_email({email_config: @secondary_email_config.to_email, m_id: get_m_id(email2[:headers]), reply:  @secondary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(reply_email1).perform
			Helpdesk::Email::IncomingEmailHandler.new(reply_email2).perform
			tickets = @account.tickets.last(2)
			tickets.each do |ticket|
				expect(@account.notes.where(notable: ticket).count).to eq(1)
			end
		end

		it 'appends a note to the existing ticket when a reply is sent to the same recipient address' do
			email1 = new_email({email_config: @primary_email_config.to_email, reply: @primary_email_config.reply_email, from: from})
			email2 = new_email({email_config: @secondary_email_config.to_email, reply: @secondary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(email1).perform
			Helpdesk::Email::IncomingEmailHandler.new(email2).perform
			reply_email1 = new_email({email_config:@primary_email_config.to_email , m_id: get_m_id(email1[:headers]), reply:  @primary_email_config.reply_email, from: from})
			reply_email2 = new_email({email_config: @secondary_email_config.to_email, m_id: get_m_id(email2[:headers]), reply:  @secondary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(reply_email1).perform
			Helpdesk::Email::IncomingEmailHandler.new(reply_email2).perform
			tickets = @account.tickets.last(2)
			tickets.each do |ticket|
				expect(@account.notes.where(notable: ticket).count).to eq(1)
			end
		end

		it 'reads the legacy Redis key format (without workspace ID) when replying to an existing email(fallback logic)' do
			allow(Account.current).to receive(:esm_ws_email_collab_v1?).and_return(false)
			email = new_email({email_config: @primary_email_config.to_email, reply: @primary_email_config.reply_email, from: from})
			redis_key = "EMAIL_TICKET_ID:%{account_id}:%{message_id}" % {account_id: @account.id, message_id: get_m_id(email[:headers])}
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			after_create_value = $redis_others.get(redis_key)
			expect(after_create_value).to be_a(String), "Expected Redis value for key #{redis_key} to be a String but got: #{after_create_value.inspect}"
			expect(after_create_value).to include(get_m_id(email[:headers]))

			reply_email = new_email({email_config:@primary_email_config.to_email , m_id: get_m_id(email[:headers]), reply:  @primary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(reply_email).perform
			after_reply_value = $redis_others.get(redis_key)
			expect(after_reply_value).to include(get_m_id(reply_email[:headers])) # should get updated to the latest(reply) message id
		end

		it 'sets the redis key with workspace ID(hash) for new emails (without an existing legacy key) and updates the same for replies' do
			email = new_email({email_config: @primary_email_config.to_email, reply: @primary_email_config.reply_email, from: from})
			redis_key = "EMAIL_TICKET_ID_V2:%{account_id}:%{message_id}" % {account_id: @account.id, message_id: get_m_id(email[:headers])}
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			after_create_value = $redis_others.hgetall(redis_key)
			expect(after_create_value).to be_a(Hash), "Expected Redis value for key #{redis_key} to be a Hash but got: #{after_create_value.inspect}"
			ticket_value = after_create_value[@primary_email_config.workspace.id.to_s]
			expect(ticket_value).to include(get_m_id(email[:headers]))

			reply_email = new_email({email_config:@primary_email_config.to_email , m_id: get_m_id(email[:headers]), reply:  @primary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(reply_email).perform
			after_reply_value = $redis_others.hgetall(redis_key)
			ticket_value = after_reply_value[@primary_email_config.workspace.id.to_s]
			expect(ticket_value).to include(get_m_id(reply_email[:headers])) # should get updated to the latest(reply) message id
		end

		it 'updates redis key when ticket is moved to a different workspace and it has an existing ticket' do
			allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
			allow_any_instance_of(Account).to receive(:business_workspace?).and_return(true)
			email = new_email({email_config: @primary_email_config.to_email, reply: @primary_email_config.reply_email, from: from})
			redis_key = "EMAIL_TICKET_ID_V2:%{account_id}:%{message_id}" % {account_id: @account.id, message_id: get_m_id(email[:headers])}
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			after_create_value = $redis_others.hgetall(redis_key)
			expect(after_create_value).to be_a(Hash), "Expected Redis value for key #{redis_key} to be a Hash but got: #{after_create_value.inspect}"
			ticket_value = after_create_value[@primary_email_config.workspace.display_id.to_s]
			expect(ticket_value).to include(get_m_id(email[:headers]))

			# Move the ticket to a different workspace
			ticket = @account.tickets.last
			ticket.workspace_id = @secondary_ws.display_id
			ticket.run_callbacks(:commit) do
				ticket.save!
			end
			allow_any_instance_of(Helpdesk::Ticket).to receive(:reply_email).and_return(@secondary_email_config.reply_email)
			reply_email = new_email({email_config: @secondary_email_config.to_email, m_id: get_m_id(email[:headers]), reply: @secondary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(reply_email).perform
			after_reply_value = $redis_others.hgetall(redis_key)
			ticket_value = after_reply_value[@secondary_email_config.workspace.display_id.to_s]
			expect(ticket_value).to include(get_m_id(reply_email[:headers])) # should get updated to the latest(reply) message id
		end

		it 'sets the redis key with ticket id and latest message id (without workspace id) for msp accounts', account_mode: :msp do
			email = new_email({email_config: @primary_email_config.to_email, reply: @primary_email_config.reply_email, from: from})
			redis_key = "EMAIL_TICKET_ID:%{account_id}:%{message_id}" % {account_id: @account.id, message_id: get_m_id(email[:headers])}
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			after_create_value = $redis_others.get(redis_key)
			expect(after_create_value).to be_a(String), "Expected Redis value for key #{redis_key} to be a String but got: #{after_create_value.inspect}"
			expect(after_create_value).to include(get_m_id(email[:headers]))

			reply_email = new_email({email_config:@primary_email_config.to_email , m_id: get_m_id(email[:headers]), reply:  @primary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(reply_email).perform
			after_reply_value = $redis_others.get(redis_key)
			expect(after_reply_value).to include(get_m_id(reply_email[:headers])) # should get updated to the latest(reply) message id
		end

		it 'extends the ticket redis expiration by 21 days after receiving a reply(key refresh during reply)' do
			email = new_email({email_config: @primary_email_config.to_email, reply: @primary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(email).perform
			redis_key = "EMAIL_TICKET_ID_V2:%{account_id}:%{message_id}" % {account_id: @account.id, message_id: get_m_id(email[:headers])}
			reply_email = new_email({email_config:@primary_email_config.to_email , m_id: get_m_id(email[:headers]), reply:  @primary_email_config.reply_email, from: from})
			Helpdesk::Email::IncomingEmailHandler.new(reply_email).perform
			after_expiry = $redis_others.ttl(redis_key)
			expected_ttl = 7 * 24 * 60 * 60
			expect(after_expiry).to be_within(10).of(expected_ttl)
		end
	end
end
