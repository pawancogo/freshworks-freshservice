require_relative '../../spec_helper'

RSpec.describe Helpdesk::ConversationsController do
  include TicketHelper
  include APIAuthHelper
  include GroupHelper
  include S3Helper
  include ConfigHelper
  include AttachmentHelper
  include NoteHelper

  setup :activate_authlogic

  context "For Web requests" do
    before do
      @account.reload
      @account.make_current
      @agent.reload
      @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Convo"}))
      @group = @account.groups.first
      @now = (Time.now.to_f * 1000).to_i
      log_in(@agent)
      stub_s3_writes
    end

    it "should send a reply to the ticket, with CC and BCC emails" do
      now = (Time.now.to_f * 1000).to_i
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      Sidekiq::Testing.inline! do
      post :reply, format: :js, params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                     :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{now}</div>",
                                                                :full_text_html =>"<div>#{now}</div>"},
                                          :cc_emails => cc_email,
                                          :bcc_emails => bcc_email,
                                          :private => "false",
                                          :source => "0",
                                          :to_emails => Faker::Internet.email,
                                          :from_email => "support@#{@account.full_domain}"
                                        },
                     :ticket_status => "",
                     :showing => "notes",
                     :since_id => "197",
                     :ticket_id => @test_ticket.display_id
                    }
      end
      response.should render_template "helpdesk/notes/create"
      replied_ticket = @account.tickets.find(@test_ticket.id)
      ticket_reply = replied_ticket.notes.last
      ticket_reply.full_text_html.should be_eql("<div>#{now}</div>")
      ticket_reply.cc_emails.should be_eql([cc_email])
      ticket_reply.bcc_emails.should be_eql([bcc_email])
    end

    it "send a reply to the ticket, with CC and BCC emails when human:true" do
      now = (Time.now.to_f * 1000).to_i
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      Sidekiq::Testing.inline! do
        post :reply, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                                            helpdesk_note: { note_body_attributes: { body_html: "<div>#{now}</div>",
                                                                                          full_text_html: "<div>#{now}</div>"},
                                                                cc_emails: cc_email,
                                                                bcc_emails: bcc_email,
                                                                private: "false",
                                                                source: "0",
                                                                to_emails: Faker::Internet.email,
                                                                from_email: "support@#{@account.full_domain}"
                                            },
                                            ticket_status: "",
                                            showing: "notes",
                                            since_id: "197",
                                            ticket_id: @test_ticket.display_id,
                                            human: "true",
                                            redirect_to: "helpdesk_ticket_index"
        }
      end
      response.should render_template "helpdesk/notes/create"
      replied_ticket = @account.tickets.find(@test_ticket.id)
      ticket_reply = replied_ticket.notes.last
      ticket_reply.full_text_html.should be_eql("<div>#{now}</div>")
      ticket_reply.cc_emails.should be_eql([cc_email])
      ticket_reply.bcc_emails.should be_eql([bcc_email])
    end

    it "should forward a ticket" do
      now = (Time.now.to_f * 1000).to_i
      post :forward, format: :js, params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                     :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{now}</div>",
                                                                :full_text_html =>"<div>#{now}</div>"},
                                          :cc_emails => "",
                                          :bcc_emails => "",
                                          :private => "true",
                                          :source => "3",
                                          :to_emails => Faker::Internet.email,
                                          :from_email => "support@#{@account.full_domain}"
                                        },
                     :ticket_status => "",
                     :showing => "notes",
                     :since_id => "197",
                     :ticket_id => @test_ticket.display_id
                    }
      response.should render_template "helpdesk/notes/create"
      @account.tickets.find(@test_ticket.id).notes.last.full_text_html.should be_eql("<div>#{now}</div>")
    end

    it "should forward a note with attachment" do
      stub_attachment_virus_check
      begin
        @ticket_note = create_note({source: @test_ticket.source,
                                 ticket_id: @test_ticket.id,
                                 user_id: @agent.id})
        attachment = create_user_draft_attachment
        attachment.should_not be_nil
        post :forward, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                       helpdesk_note: { note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                  full_text_html: "<div>#{@now}</div>"},
                                            cc_emails: "",
                                            bcc_emails: "",
                                            private: "true",
                                            source: "6",
                                            to_emails: Faker::Internet.email,
                                            from_email: "support@#{@account.full_domain}",
                                            conv_id: @ticket_note.id,
                                          },

                       ticket_status: "",
                       showing: "notes",
                       ticket_id: @test_ticket.display_id,
                         'send-fwd-email_file_c_c' => attachment.id

                      }
        new_note = @test_ticket.notes.last
        new_note.should_not be_nil
        item = @account.attachments.find_by(attachable_id: new_note.id)
        item.should_not be_nil
        response.should render_template "helpdesk/notes/create"
        @account.tickets.find(@test_ticket.id).notes.last.full_text_html.should be_eql("<div>#{@now}</div>")
      end
    end

   it "should forward a private note" do
      @ticket_note = create_note({source: @test_ticket.source,
                               ticket_id: @test_ticket.id,
                               user_id: @agent.id})
      post :forward, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                     helpdesk_note: { note_body_attributes: { body_html: "<div>private note forward</div>",
                                                                full_text_html: "<div>private note forward</div>"},
                                          cc_emails: "",
                                          bcc_emails: "",
                                          private: "true",
                                          source: "6",
                                          to_emails: Faker::Internet.email,
                                          from_email: "support@#{@account.full_domain}",
                                          conv_id: @ticket_note.id,
                                          private_note_forward: true
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     ticket_id: @test_ticket.display_id,
                    }
      forwarded_private_note = @test_ticket.notes.last
      forwarded_private_note.should_not be_nil
      forwarded_private_note.private.should eql(true)
      response.should render_template "helpdesk/notes/create"
      @account.tickets.find(@test_ticket.id).notes.last.full_text_html.should be_eql('<div>private note forward</div>')
    end

  it 'should reply to private note' do
    email_config = @account.email_configs.find_by(to_email: "it@#{@account.full_domain}")
    @ticket_note = create_note({source: @test_ticket.source,
                               ticket_id: @test_ticket.id,
                               user_id: @agent.id})
    post :reply, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                   helpdesk_note: { note_body_attributes: { body_html: "<div>private note reply</div>",
                                                            full_text_html: "<div>private note reply</div>"},
                                          cc_emails: "",
                                          bcc_emails: "",
                                          private: "true",
                                          source: "2",
                                          to_emails: Faker::Internet.email,
                                          email_config_id: email_config.id,
                                          from_email: "support@#{@account.full_domain}",
                                          conv_id: @ticket_note.id,
                                          private_note_reply: true
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     quoted_text_html: "",
                     ticket_id: @test_ticket.display_id,
                    }
      replied_private_note = @test_ticket.notes.last
      replied_private_note.should_not be_nil
      replied_private_note.private.should eql(true)
      response.should render_template "helpdesk/notes/create"
      @account.tickets.find(@test_ticket.id).notes.last.full_text_html.should be_eql('<div>private note reply</div>')
    end

    it "should fail adding a note from forwarded email" do
      now = (Time.now.to_f * 1000).to_i
      allow_any_instance_of(Helpdesk::Note).to receive(:save_note).and_return(false)
      post :forward, format: :js, params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                     :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{now}</div>",
                                                                :full_text_html =>"<div>#{now}</div>"},
                                          :private => "true",
                                          :source => "0",
                                          :to_emails => Faker::Internet.email,
                                          :from_email => "support@#{@account.full_domain}"
                                        },
                     :ticket_status => "",
                     :showing => "notes",
                     :since_id => "197",
                     :ticket_id => @test_ticket.display_id
                    }
      expect(response.body).to include("error")
    end

    it "should forward a ticket for web_request" do
      now = (Time.now.to_f * 1000).to_i
      email_config = @account.email_configs.find_by(to_email: "it@#{@account.full_domain}")
      allow(controller).to receive(:web_request?).and_return(true)
      post :forward, params: { reply_email: { id: "it@#{@account.full_domain}" },
                     helpdesk_note: { note_body_attributes: { body_html: "<div>#{now}</div>",
                                                                full_text_html: "<div>#{now}</div>"},
                                          cc_emails: "",
                                          bcc_emails: "",
                                          private: "true",
                                          source: "3",
                                          to_emails: Faker::Internet.email,
                                          email_config_id: email_config.id,
                                          from_email: "<it@#{@account.full_domain}>"
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     ticket_id: @test_ticket.display_id
                    }
      expect(flash[:notice]).to be_eql(I18n.t(:'fwd_success_msg'))
      @account.tickets.find(@test_ticket.id).notes.last.full_text_html.should be_eql("<div>#{now}</div>")
    end

    it "should fail to forward a ticket if from_email is found tampered" do
      now = (Time.now.to_f * 1000).to_i
      email_config = @account.email_configs.find_by(to_email: "it@#{@account.full_domain}")
      allow(controller).to receive(:web_request?).and_return(true)
      post :forward, params: { reply_email: { id: "it@#{@account.full_domain}" },
                     helpdesk_note: { note_body_attributes: { body_html: "<div>#{now}</div>",
                                                                full_text_html:"<div>#{now}</div>"},
                                          cc_emails: "",
                                          bcc_emails: "",
                                          private: "true",
                                          source: "3",
                                          to_emails: Faker::Internet.email,
                                          email_config_id: email_config.id,
                                          from_email: "helpdesk_TAMPERED@#{@account.full_domain}"
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     ticket_id: @test_ticket.display_id
                    }
      expect(flash[:error]).to be_eql(I18n.t('validation.suspicious_activity'))
    end

    it "should forward a ticket with attachment" do
      begin
        stub_attachment_virus_check
        new_ticket = create_ticket({status: 2,
                                    attachments: {resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                                      description: Faker::Lorem.characters(number: 10)
                                                    }
                                      }, @group)
        attachment = create_user_draft_attachment
        attachment.should_not be_nil
        post :forward, format: :js, params: {reply_email: { id: "support@#{@account.full_domain}" },
                        helpdesk_note: { note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                      full_text_html: "<div>#{@now}</div>"},
                                            cc_emails: "",
                                            bcc_emails: "",
                                            private: "true",
                                            source: "6",
                                            to_emails: Faker::Internet.email,
                                            from_email: "support@#{@account.full_domain}"
                                          },
                       ticket_status: "",
                       showing: "notes",
                       ticket_id: new_ticket.display_id,
                        'send-fwd-email_file_c_c' => attachment.id
                      }
        new_ticket.reload
        new_note = new_ticket.notes.last
        new_note.should_not be_nil
        item = @account.attachments.find_by(attachable_id: new_note.id)
        item.should_not be_nil
        item.attachable_type.should eql "Helpdesk::Note"
        response.should render_template "helpdesk/notes/create"
        @account.tickets.find(new_ticket.id).notes.last.full_text_html.should be_eql("<div>#{@now}</div>")
      end
    end

    it "should not forward a ticket with attachment_resource nil" do
      test_ticket = create_ticket({ status: 2 }, @groups)
      begin
        post :forward, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                         helpdesk_note: { note_body_attributes: {body_html: "<div>#{@now}</div>",
                                                                      full_text_html: "<div>#{@now}</div>"},
                                            cc_emails: "",
                                            attachments: [{resource: ""}],
                                            bcc_emails: "",
                                            private: "true",
                                            source: "3",
                                            to_emails: Faker::Internet.email,
                                            from_email: "support@#{@account.full_domain}"
                                          },
                         ticket_status: "",
                         showing: "notes",
                         since_id: "197",
                         ticket_id: test_ticket.display_id
        }
      rescue Exception => e
        test_ticket.reload
        test_ticket.notes.should be_empty
      ensure
        test_ticket.destroy
      end
    end

    it "should render a error page for ticket with notes where attachment_resource nil " do
      test_ticket = create_ticket({ status: 2 }, @groups)
      # Adding a new note to the ticket
      test_ticket.notes.create!(
        id: 10,
        user_id: 614,
        source: 4,
        incoming: false,
        private: true,
        notable_id: test_ticket.id,
        notable_type: "Helpdesk::Ticket",
        account_id: 1,
        meta_info: nil
      )
      begin
        post :forward, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                                              helpdesk_note: { note_body_attributes: {body_html: "<div>#{@now}</div>",
                                                                                      full_text_html: "<div>#{@now}</div>"},
                                                               cc_emails: "",
                                                               attachments: [{resource: ""}],
                                                               bcc_emails: "",
                                                               private: "true",
                                                               source: "3",
                                                               to_emails: Faker::Internet.email,
                                                               from_email: "support@#{@account.full_domain}",
                                                               conv_id:10
                                              },
                                              ticket_status: "",
                                              showing: "notes",
                                              since_id: "197",
                                              ticket_id: test_ticket.display_id
        }
        response.should render_template "helpdesk/notes/error"
      end
    end

    it "should forward a ticket with invalid params by eliminating them" do
      now = (Time.now.to_f * 1000).to_i
      post :forward, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                     helpdesk_note: { note_body_attributes: { body_html: "<div>#{now}</div>",
                                                                full_text_html: "<div>#{now}</div>"},
                                          cc_emails: "",
                                          bcc_emails: "",
                                          private: "true",
                                          source: "3",
                                          to_emails: Faker::Internet.email,
                                          from_email: "support@#{@account.full_domain}",
                                          user_id: '5',
                                          conv_id: "10"
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     ticket_id: @test_ticket.display_id
                    }
      response.should render_template "helpdesk/notes/create"
      @account.tickets.find(@test_ticket.id).notes.last.full_text_html.should be_eql("<div>#{now}</div>")
      expect(@test_ticket.notes.last.user_id).to be_eql(5)
      @test_ticket.notes.last.destroy
    end

    it ' should show full text of a note' do
      post :forward, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                     helpdesk_note: { note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                full_text_html: "<div>#{@now}</div>"},
                                          cc_emails: "",
                                          bcc_emails: "",
                                          private: "true",
                                          source: "3",
                                          to_emails: Faker::Internet.email,
                                          from_email: "support@#{@account.full_domain}"
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     ticket_id: @test_ticket.display_id
                    }
      @note = @account.tickets.find(@test_ticket.id).notes.last
      get :full_text, params: {id: @note.id, ticket_id: @test_ticket.display_id}
      expect(response.body).to include("<div>#{@now}</div>")
    end

    it "should add a private note to a ticket" do
      now = (Time.now.to_f * 1000).to_i
      post :note, format: :js, params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                     :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{now}</div>"},
                                          :private => "true",
                                          :source => "2"
                                        },
                     :ticket_status => "",
                     :showing => "notes",
                     :since_id => "197",
                     :ticket_id => @test_ticket.display_id
                    }
      response.should render_template "helpdesk/notes/create"
      private_note = @account.tickets.find(@test_ticket.id).notes.last
      private_note.full_text_html.should be_eql("<div>#{now}</div>")
      private_note.private.should be_truthy
    end

    it "should add a private note to a ticket and change the status when showing activities" do
      note_body = Faker::Lorem.sentence(word_count: 3)
      test_tkt = create_ticket({ :status => 2 })
      post :note, format: :js, params: {  :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{note_body}</div>"},
                                          :private => "true",
                                          :source => "2"
                                        },
                     :ticket_status => "6", # waiting on customer - 6
                     :showing => "activities",
                     :since_id => "197",
                     :ticket_id => test_tkt.display_id
                    }
      response.should render_template "helpdesk/notes/create"
      private_note = @account.tickets.find(test_tkt.id).notes.last
      private_note.full_text_html.should be_eql("<div>#{note_body}</div>")
      private_note.private.should be_truthy
      test_tkt.status.eql?(6)
    end

    it "should add reply to ticket for nmobile format" do
     now = (Time.now.to_f * 1000).to_i
     allow_any_instance_of(Helpdesk::Attachment).to receive(:attachment_has_virus?).and_return(false)
     body_html = "<div>#{now}</div>"
     post :reply , params: { :reply_email => { :id => "support@#{@account.full_domain}"},
                     :helpdesk_note => {
                                         :note_body_attributes => {:body_html => body_html,
                                                                   :full_text_html => "<div>#{now}</div>"},
                                         :private => "0",
                                         :source => "0",
                                         :to_emails => "#{@agent.email}",
                                         :from_email => "support@#{@account.full_domain}",
                                         :bcc_emails => ""
                                        },
                     :ticket_status => "",
                     :ticket_id => @test_ticket.display_id,
                     :since_id => "-1",
                     :showing => "notes",
                     format: :nmobile
                   }
      expect(@test_ticket.notes.last.note_body.body_html).to be_eql(body_html)
    end

    it "should add reply to related tickets with shared note attachments" do
     Sidekiq::Worker.clear_all
     now = (Time.now.to_f * 1000).to_i
     allow_any_instance_of(Helpdesk::Attachment).to receive(:attachment_has_virus?).and_return(false)
     attachment = create_sample_attachment
     cloud_file_attachment = { url: 'test@sample.com', created_at: now, updated_at: now, filename: 'test_attachment', application_id: 1, provider: "freshbooks" }
     Sidekiq::Testing.fake! do
       post :reply , params: { reply_email: { id: "support@#{@account.full_domain}"},
                       helpdesk_note: {
                         note_body_attributes: { body_html: "<div>#{now}</div>",
                                                 full_text_html: "<div>#{now}</div>" },
                         private: '0',
                         source: '0',
                         to_emails: "#{@agent.email}",
                         from_email: "support@#{@account.full_domain}",
                         bcc_emails: '',
                         attachments: [{ resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                         description: Faker::Lorem.characters(number: 10) }]
                       },
                       ticket_status: '',
                       ticket_id: @test_ticket.display_id,
                       since_id: '-1',
                       showing: 'notes',
                       add_notes_to_related_tickets: { value: '1' },
                       shared_attachments: [attachment.id],
                       cloud_file_attachments: [cloud_file_attachment]
       }
     end
      expect(AddNoteToRelatedTickets).to have(1).jobs
      expect(@test_ticket.notes.last.shared_attachments).not_to be_empty
    end

    it "should add a KBase article of ticket" do
     now = (Time.now.to_f * 1000).to_i
     post :reply , params: { :reply_email => { :id => "support@#{@account.full_domain}"},
                     :helpdesk_note => { :cc_emails => ["kbase@#{@account.full_domain}"],
                                         :note_body_attributes => {:body_html => "<div>#{now}</div>",
                                                                   :full_text_html => "<div>#{now}</div>"},
                                         :private => "0",
                                         :source => "0",
                                         :to_emails => "#{@agent.email}",
                                         :from_email => "support@#{@account.full_domain}",
                                         :bcc_emails => ""
                                        },
                     :ticket_status => "",
                     :ticket_id => @test_ticket.display_id,
                     :since_id => "-1",
                     :showing => "notes"
                   }
      @account.solution_articles.find_by(title: @test_ticket.subject).should be_an_instance_of(Solution::Article)
    end

    it "should throw exception while adding a KBase article of ticket" do
      now = (Time.now.to_f * 1000).to_i
      allow_any_instance_of(Helpdesk::ConversationsController).to receive(:create_article).and_raise(StandardError.new("Instance method error"))
      post :reply , params: { reply_email: { id: "support@#{@account.full_domain}"},
                              helpdesk_note: { cc_emails: ["kbase@#{@account.full_domain}"],
                                                  note_body_attributes: {body_html: "<div>#{now}</div>",
                                                                         full_text_html: "<div>#{now}</div>"},
                                                  private: "0",
                                                  source: "0",
                                                  to_emails: "#{@agent.email}",
                                                  from_email: "support@#{@account.full_domain}",
                                                  bcc_emails: ""
                              },
                              ticket_status: "",
                              ticket_id: @test_ticket.display_id,
                              since_id: "-1",
                              showing: "notes"
      }
      @account.solution_articles.find_by(title: @test_ticket.subject).should be_nil
    end

    it "should add a KBase article of ticket with page number" do
     now = (Time.now.to_f * 1000).to_i
     post :reply , params: { :reply_email => { :id => "support@#{@account.full_domain}"},
                     :helpdesk_note => { :cc_emails => ["kbase@#{@account.full_domain}"],
                                         :note_body_attributes => {:body_html => "<div>#{now}</div>",
                                                                   :full_text_html => "<div>#{now}</div>"},
                                         :private => "0",
                                         :source => "0",
                                         :to_emails => "#{@agent.email}",
                                         :from_email => "support@#{@account.full_domain}",
                                         :bcc_emails => ""
                                        },
                     :ticket_status => "",
                     :ticket_id => @test_ticket.display_id,
                     :since_id => "-1",
                     :showing => "notes",
                     page: "1"
                   }
      @account.solution_articles.find_by(title: @test_ticket.subject).should be_an_instance_of(Solution::Article) and expect(response.body).to include("page=1")
    end

    it "should send reply and set status as pending" do
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      Sidekiq::Testing.inline! do
        Account.current.features.priority_matrix.create
        post :send_and_set_as, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                       helpdesk_note: {  note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                  full_text_html: "<div>#{@now}</div>"},
                                            cc_emails: cc_email,
                                            bcc_emails: bcc_email,
                                            private: 'false',
                                            source: '0',
                                            to_emails: Faker::Internet.email,
                                            from_email: "support@#{@account.full_domain}"
                                          },
                       actual_action: 'reply',
                       ticket_status: '',
                       showing: 'notes',
                       since_id: '197',
                       ticket_id: @test_ticket.display_id,
                       helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::PENDING,
                            urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],  impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}
                      }
      end
        response.should render_template "helpdesk/notes/create"
        replied_ticket = @account.tickets.find(@test_ticket.id)
        ticket_reply = replied_ticket.notes.last
        ticket_reply.full_text_html.should be_eql("<div>#{@now}</div>")
        ticket_reply.cc_emails.should be_eql([cc_email])
        ticket_reply.bcc_emails.should be_eql([bcc_email])
        replied_ticket.status.should be_eql(::Ticket::TicketField::TicketStatus::PENDING)
        replied_ticket.urgency.should be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
        replied_ticket.impact.should be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        replied_ticket.priority.should be_eql(@account.priority_matrix_values_from_cache.priority_values["#{replied_ticket.urgency}_#{replied_ticket.impact}"].to_i)
    end

    it "should send reply and set status as pending if edit_ticket_properties privilege is false" do
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      allow_any_instance_of(Helpdesk::ConversationsController).to receive(:privilege?).with(:edit_ticket_properties).and_return(false)
      allow_any_instance_of(Helpdesk::ConversationsController).to receive(:privilege?).with(:reply_ticket).and_return(true)
      allow_any_instance_of(Helpdesk::ConversationsController).to receive(:privilege?).with(:view_contacts, nil, options: {}).and_return(true)
      allow_any_instance_of(Helpdesk::ConversationsController).to receive(:privilege?).with(:manage_tickets).and_return(true)
      allow_any_instance_of(Helpdesk::ConversationsController).to receive(:privilege?).with(anything, instance_of(Helpdesk::Ticket)).and_return(true)
      Sidekiq::Testing.inline! do
        Account.current.features.priority_matrix.create
        post :send_and_set_as, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                                                      helpdesk_note: {  note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                                                full_text_html: "<div>#{@now}</div>"},
                                                                        cc_emails: cc_email,
                                                                        bcc_emails: bcc_email,
                                                                        private: 'false',
                                                                        source: '0',
                                                                        to_emails: Faker::Internet.email,
                                                                        from_email: "support@#{@account.full_domain}"
                                                      },
                                                      actual_action: 'reply',
                                                      ticket_status: '',
                                                      showing: 'notes',
                                                      since_id: '197',
                                                      ticket_id: @test_ticket.display_id,
                                                      helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                                        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],  impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}
        }
      end
      response.should render_template "helpdesk/notes/create"
      replied_ticket = @account.tickets.find(@test_ticket.id)
      ticket_reply = replied_ticket.notes.last
      ticket_reply.full_text_html.should be_eql("<div>#{@now}</div>")
      ticket_reply.cc_emails.should be_eql([cc_email])
      ticket_reply.bcc_emails.should be_eql([bcc_email])
      replied_ticket.status.should be_eql(::Ticket::TicketField::TicketStatus::PENDING)
      replied_ticket.urgency.should be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:low])
      replied_ticket.impact.should be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
      replied_ticket.priority.should be_eql(@account.priority_matrix_values_from_cache.priority_values["#{replied_ticket.urgency}_#{replied_ticket.impact}"].to_i)
    end

    it "should send an error while reply when you do not have reply PRIVILEGES" do
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      allow_any_instance_of(Helpdesk::ConversationsController).to receive(:privilege?).with(:reply_ticket).and_return(false)
      allow_any_instance_of(Helpdesk::ConversationsController).to receive(:privilege?).with(:edit_ticket_properties).and_return(true)
      Sidekiq::Testing.inline! do
        Account.current.features.priority_matrix.create
        post :send_and_set_as, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                                                      helpdesk_note: {  note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                                                full_text_html: "<div>#{@now}</div>"},
                                                                        cc_emails: cc_email,
                                                                        bcc_emails: bcc_email,
                                                                        private: 'false',
                                                                        source: '0',
                                                                        to_emails: Faker::Internet.email,
                                                                        from_email: "support@#{@account.full_domain}"
                                                      },
                                                      actual_action: 'reply',
                                                      ticket_status: '',
                                                      showing: 'notes',
                                                      since_id: '197',
                                                      ticket_id: @test_ticket.display_id,
                                                      helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                                        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],  impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}
        }
      end
      expect(response.body).to include("window.location.href = \"/helpdesk/tickets/#{@test_ticket.display_id}/conversations/send_and_set_as?url=http%3A%2F%2Flocalhost.freshgenie.com%2Fsupport%2Flogin\";")
    end

    it "should send Js reply and set status as pending" do
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      Sidekiq::Testing.inline! do
        Account.current.features.priority_matrix.create
        post :send_and_set_as, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                                                      helpdesk_note: {  note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                                                full_text_html: "<div>#{@now}</div>"},
                                                                        cc_emails: cc_email,
                                                                        bcc_emails: bcc_email,
                                                                        private: 'false',
                                                                        source: '0',
                                                                        to_emails: Faker::Internet.email,
                                                                        from_email: "support@#{@account.full_domain}",
                                                                        private_note_reply: true
                                                      },
                                                      add_notes_to_related_tickets: { value: '1' },
                                                      send_and_set_for_br:3,
                                                      helpdesk:{
                                                        tags: %w[support bug urgent]
                                                      },
                                                      actual_action: 'reply',
                                                      ticket_status: '',
                                                      showing: 'notes',
                                                      since_id: '197',
                                                      ticket_id: @test_ticket.display_id,
                                                      helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                                        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],  impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}
        }
      end
      response.should render_template "helpdesk/notes/create"
      replied_ticket = @account.tickets.find(@test_ticket.id)
      ticket_reply = replied_ticket.notes.last
      ticket_reply.full_text_html.should be_eql("<div>#{@now}</div>")
      ticket_reply.cc_emails.should be_eql([cc_email])
      ticket_reply.bcc_emails.should be_eql([bcc_email])
      replied_ticket.status.should be_eql(::Ticket::TicketField::TicketStatus::PENDING)
      replied_ticket.urgency.should be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
      replied_ticket.impact.should be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      replied_ticket.priority.should be_eql(@account.priority_matrix_values_from_cache.priority_values["#{replied_ticket.urgency}_#{replied_ticket.impact}"].to_i)
    end

    it "should send error reply and set status as pending " do
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      allow_any_instance_of(ActiveModel::Errors).to receive(:blank?).and_return(false)
      Sidekiq::Testing.inline! do
        Account.current.features.priority_matrix.create
        post :send_and_set_as, format: :js, params: { reply_email: { id: "support@#{@account.full_domain}" },
                                                      helpdesk_note: {  note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                                                full_text_html: "<div>#{@now}</div>"},
                                                                        cc_emails: cc_email,
                                                                        bcc_emails: bcc_email,
                                                                        private: 'false',
                                                                        source: '0',
                                                                        to_emails: Faker::Internet.email,
                                                                        from_email: "support@#{@account.full_domain}",
                                                                        private_note_reply: true
                                                      },
                                                      add_notes_to_related_tickets: { value: '1' },
                                                      send_and_set_for_br:3,
                                                      helpdesk:{
                                                        tags: %w[support bug urgent]
                                                      },
                                                      actual_action: 'reply',
                                                      ticket_status: '',
                                                      showing: 'notes',
                                                      since_id: '197',
                                                      ticket_id: @test_ticket.display_id,
                                                      helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                                        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],  impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}
        }
      end
      expect(response.content_type).to eq 'text/javascript; charset=utf-8'
      expect(response).to render_template("helpdesk/notes/error")
    end

    it "should send json error reply and set status as pending for mobile api call" do
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      allow_any_instance_of(ActiveModel::Errors).to receive(:blank?).and_return(false)
      Sidekiq::Testing.inline! do
        Account.current.features.priority_matrix.create
        post :send_and_set_as, format: :nmobile, params: { reply_email: { id: "support@#{@account.full_domain}" },
                                                      helpdesk_note: {  note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                                                full_text_html: "<div>#{@now}</div>"},
                                                                        cc_emails: cc_email,
                                                                        bcc_emails: bcc_email,
                                                                        private: 'false',
                                                                        source: '0',
                                                                        to_emails: Faker::Internet.email,
                                                                        from_email: "support@#{@account.full_domain}",
                                                                        private_note_reply: true
                                                      },
                                                      add_notes_to_related_tickets: { value: '1' },
                                                      send_and_set_for_br:3,
                                                      helpdesk:{
                                                        tags: %w[support bug urgent]
                                                      },
                                                      actual_action: 'reply',
                                                      ticket_status: '',
                                                      showing: 'notes',
                                                      since_id: '197',
                                                      ticket_id: @test_ticket.display_id,
                                                      helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                                        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],  impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}
        }
      end
      expect(response.content_type).to eq 'application/json; charset=utf-8'
    end

    it "should send html error page reply and set status as pending " do
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      allow_any_instance_of(ActiveModel::Errors).to receive(:blank?).and_return(false)
      Sidekiq::Testing.inline! do
        Account.current.features.priority_matrix.create
        post :send_and_set_as, format: :html, params: { reply_email: { id: "support@#{@account.full_domain}" },
                                                      helpdesk_note: {  note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                                                full_text_html: "<div>#{@now}</div>"},
                                                                        cc_emails: cc_email,
                                                                        bcc_emails: bcc_email,
                                                                        private: 'false',
                                                                        source: '0',
                                                                        to_emails: Faker::Internet.email,
                                                                        from_email: "support@#{@account.full_domain}",
                                                                        private_note_reply: true
                                                      },
                                                      add_notes_to_related_tickets: { value: '1' },
                                                      send_and_set_for_br:3,
                                                      helpdesk:{
                                                        tags: %w[support bug urgent]
                                                      },
                                                      actual_action: 'reply',
                                                      ticket_status: '',
                                                      showing: 'notes',
                                                      since_id: '197',
                                                      ticket_id: @test_ticket.display_id,
                                                      helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                                        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],  impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}
        }
      end
      expect(response.content_type).to eq 'text/html; charset=utf-8'
    end

    it "should add a private note to a ticket and set status as Resolved" do
      note_body = Faker::Lorem.sentence(word_count: 3)
      test_tkt = create_ticket({ :status => 2 })
      Sidekiq::Testing.inline! do
      post :send_and_set_as, format: :js, params: {  :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{note_body}</div>"},
                                          :private => "true",
                                          :source => "2"
                                        },
                     :ticket_id => test_tkt.display_id,
                     :helpdesk_ticket => {:status => ::Ticket::TicketField::TicketStatus::RESOLVED,
                            :urgency => TicketConstants::URGENCY_KEYS_BY_TOKEN[:high], :impact => TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}
                    }
      end
      response.should render_template "helpdesk/notes/create"
      resp_tkt = @account.tickets.find(test_tkt.id)
      private_note = resp_tkt.notes.last
      private_note.full_text_html.should be_eql("<div>#{note_body}</div>")
      private_note.private.should be_truthy
      resp_tkt.status.eql?(::Ticket::TicketField::TicketStatus::RESOLVED)
      resp_tkt.urgency.should be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
      resp_tkt.impact.should be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      resp_tkt.priority.should be_eql(@account.priority_matrix_values_from_cache.priority_values["#{resp_tkt.urgency}_#{resp_tkt.impact}"].to_i)
    end

    it "should add reply to note of a ticket" do
      note_body = Faker::Lorem.sentence(word_count: 3)
      test_tkt = create_ticket({ :status => 2 })
      Sidekiq::Testing.inline! do
      post :reply, format: :js, params: {  :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{note_body}</div>"},
                                          :source => "2"
                                        },
                                        actual_action: "reply",
                     :ticket_id => test_tkt.display_id,
                    }
      end
      expect(flash[:notice]).to be_eql(I18n.t(:'flash.tickets.reply.success'))
      response.should render_template "helpdesk/notes/create"
      resp_tkt = @account.tickets.find(test_tkt.id)
      note = resp_tkt.notes.last
      note.full_text_html.should be_eql("<div>#{note_body}</div>")
      resp_tkt.priority.should be_eql(@account.priority_matrix_values_from_cache.priority_values["#{resp_tkt.urgency}_#{resp_tkt.impact}"].to_i)
    end

    it "should add reply for web_request" do
     test_tkt = create_ticket({ status: 2 })
     note_body = Faker::Lorem.sentence(word_count: 3)
      Sidekiq::Testing.inline! do
        email_config = @account.email_configs.find_by(to_email: "it@#{@account.full_domain}")
        allow(controller).to receive(:web_request?).and_return(true)
        post :reply, params: { reply_email: { id: "it@#{@account.full_domain}" },
                       helpdesk_note: { note_body_attributes: { body_html: "<div>#{note_body}</div>"},
                                            source: "0",
                                            from_email: "<it@#{@account.full_domain}>",
                                            email_config_id: email_config.id
                                          },
                       actual_action: "reply",
                       ticket_id: test_tkt.display_id,
                      }
      end
        expect(flash[:notice]).to be_eql(I18n.t(:'flash.tickets.reply.success'))
        resp_tkt = @account.tickets.find(test_tkt.id)
        response.should redirect_to helpdesk_ticket_url(resp_tkt)
        note = resp_tkt.notes.last
        note.full_text_html.should be_eql("<div>#{note_body}</div>")
        resp_tkt.priority.should be_eql(@account.priority_matrix_values_from_cache.priority_values["#{resp_tkt.urgency}_#{resp_tkt.impact}"].to_i)
    end

    it "should fail to add reply for web_request if from_email is found tampered" do
     test_tkt = create_ticket({ status: 2 })
     note_body = Faker::Lorem.sentence(word_count: 3)
      Sidekiq::Testing.inline! do
        email_config = @account.email_configs.find_by(to_email: "it@#{@account.full_domain}")
        allow(controller).to receive(:web_request?).and_return(true)
        post :reply, params: { reply_email: { id: "it@#{@account.full_domain}" },
                       helpdesk_note: { note_body_attributes: { body_html: "<div>#{note_body}</div>"},
                                            source: "0",
                                            from_email: "<helpdes_TAMPERED@#{@account.full_domain}>",
                                            email_config_id: email_config.id
                                          },
                       actual_action: "reply",
                       ticket_id: test_tkt.display_id,
                      }
      end
        expect(flash[:error]).to be_eql(I18n.t('validation.suspicious_activity'))
        resp_tkt = @account.tickets.find(test_tkt.id)
        response.should redirect_to helpdesk_ticket_url(resp_tkt)
        note = resp_tkt.notes.last
        note.full_text_html.should_not be_eql("<div>#{note_body}</div>")
    end

    it "should fail adding reply to note of a ticket" do
      note_body = Faker::Lorem.sentence(word_count: 3)
      test_tkt = create_ticket({ :status => 2 })
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Helpdesk::Note).to receive(:save_note).and_return(false)
      post :reply, params: {  :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{note_body}</div>"},
                                          :private => "true",
                                          :source => "1"
                                        },
                                        actual_action: "reply",
                     :format => "js",
                     :ticket_id => test_tkt.display_id,
                    }
      end
      expect(response.body).to include("error")
    end

    describe 'closure rules' do

      before_all do
        Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
      end

      it "should send reply and set status as closed if closure rules are satisfied" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      parent_tkt = create_ticket
      now = (Time.now.to_f * 1000).to_i
      cc_email = Faker::Internet.email
      bcc_email = Faker::Internet.email
      allow_any_instance_of(ActiveModel::Errors).to receive(:blank?).and_return(true)
      Sidekiq::Testing.inline! do
        Account.current.features.priority_matrix.create
        post :send_and_set_as, format: :js, params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                       :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{now}</div>",
                                                                  :full_text_html =>"<div>#{now}</div>"},
                                            :cc_emails => cc_email,
                                            :bcc_emails => bcc_email,
                                            :private => "false",
                                            :source => "0",
                                            :to_emails => Faker::Internet.email,
                                            :from_email => "support@#{@account.full_domain}"
                                          },
                       :ticket_status => "",
                       :showing => "notes",
                       :since_id => "197",
                       :ticket_id => parent_tkt.display_id,
                       :helpdesk_ticket => {:status => ::Ticket::TicketField::TicketStatus::CLOSED}
                      }
        end
        closure_rules.destroy
        response.should render_template "helpdesk/notes/create"
        replied_ticket = @account.tickets.find(parent_tkt.id)
        replied_ticket.status.should be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
      end

      it "should fail adding reply and set status as closed if closure rules are not satisfied" do
        closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
        parent_tkt = create_ticket
        now = (Time.now.to_f * 1000).to_i
        cc_email = Faker::Internet.email
        bcc_email = Faker::Internet.email
        Sidekiq::Testing.inline! do
          Account.current.features.priority_matrix.create
          post :send_and_set_as, format: :js, params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                         :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{now}</div>",
                                                                    :full_text_html =>"<div>#{now}</div>"},
                                              :cc_emails => cc_email,
                                              :bcc_emails => bcc_email,
                                              :private => "false",
                                              :source => "0",
                                              :to_emails => Faker::Internet.email,
                                              :from_email => "support@#{@account.full_domain}"
                                            },
                         :ticket_status => "",
                         :showing => "notes",
                         :since_id => "197",
                         :ticket_id => parent_tkt.display_id,
                         :helpdesk_ticket => {:status => ::Ticket::TicketField::TicketStatus::CLOSED}
                        }
        end
        closure_rules.destroy
        expect(response.body).to include("error")
        replied_ticket = @account.tickets.find(parent_tkt.id)
        replied_ticket.status.should_not be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
      end
    end

    it "should fail adding reply and set status as closed when child tickets are not closed" do
      begin
        @account.configs.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
        closure_rules = create_ticket_config({config: {ticket: {incident: {closed: ["check_child_tickets_closed"], resolved: []}, service_request: {closed: [], resolved: []}}}})
        parent_tkt = create_ticket
        child_tkt = create_ticket({
                      requester_id: @agent.id,
                      subject: "#{parent_tkt.subject}_child_tkt",
                      status: ::Ticket::TicketField::TicketStatus::OPEN })
        parent_tkt.minor_tickets_association.build(minor_ticket_id: child_tkt.id)
        parent_tkt.save
        cc_email = Faker::Internet.email
        bcc_email = Faker::Internet.email
        Sidekiq::Testing.inline! do
            post :send_and_set_as, format: :html, params: { reply_email: { id: "support@#{@account.full_domain}" },
                           helpdesk_note: { note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                      full_text_html: "<div>#{@now}</div>"},
                                                cc_emails: cc_email,
                                                bcc_emails: bcc_email,
                                                private: "false",
                                                source: "0",
                                                to_emails: Faker::Internet.email,
                                                from_email: "support@#{@account.full_domain}"
                                              },
                           ticket_status: "",
                           showing: "notes",
                           since_id: "197",
                           ticket_id: parent_tkt.display_id,
                           helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::CLOSED}
                          }
          end
        parent_tkt.status.should_not be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
      ensure
        closure_rules&.destroy
        parent_tkt&.destroy
        child_tkt&.destroy
      end
    end

    it "should fail adding reply and set status as closed when child tickets are neither closed nor resolved" do
      begin
        @account.configs.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
        closure_rules = create_ticket_config({config: {ticket: {incident: {closed: ["check_child_tickets_closed_or_resolved"], resolved: []}, service_request: {closed: [], resolved: []}}}})
        parent_tkt = create_ticket
        child_tkt = create_ticket({
                      requester_id: @agent.id,
                      subject: "#{parent_tkt.subject}_child_tkt",
                      status: ::Ticket::TicketField::TicketStatus::OPEN })
        parent_tkt.minor_tickets_association.build(minor_ticket_id: child_tkt.id)
        parent_tkt.save
        cc_email = Faker::Internet.email
        bcc_email = Faker::Internet.email
        Sidekiq::Testing.inline! do
            post :send_and_set_as, format: :nmobile, params: { reply_email: { id: "support@#{@account.full_domain}" },
                           helpdesk_note: { note_body_attributes: { body_html: "<div>#{@now}</div>",
                                                                      full_text_html: "<div>#{@now}</div>"},
                                                cc_emails: cc_email,
                                                bcc_emails: bcc_email,
                                                private: "false",
                                                source: "0",
                                                to_emails: Faker::Internet.email,
                                                from_email: "support@#{@account.full_domain}"
                                              },
                           ticket_status: "",
                           showing: "notes",
                           since_id: "197",
                           ticket_id: parent_tkt.display_id,
                           helpdesk_ticket: {status: ::Ticket::TicketField::TicketStatus::CLOSED}
                          }
          end
          parent_tkt.status.should_not be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
        ensure
          closure_rules&.destroy
          parent_tkt&.destroy
          child_tkt&.destroy
        end
      end

    # Keep this last as ticket_cc is being changed
    it "should add a reply and alter reply_cc" do
      @test_ticket.cc_email = { :cc_emails => ["superman@justiceleague.com"], :fwd_emails => [], :reply_cc => ["superman@justiceleague.com"] }
      @test_ticket.save

      now = (Time.now.to_f * 1000).to_i
      post :reply, format: :js, params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                     :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{now}</div>",
                                                                :full_text_html =>"<div>#{now}</div>"},
                                          :cc_emails => "batman@gothamcity.com, avengers@superheroes.com",
                                          :private => "false",
                                          :source => "0",
                                          :to_emails => Faker::Internet.email,
                                          :from_email => "support@#{@account.full_domain}"
                                        },
                     :ticket_status => "",
                     :showing => "notes",
                     :ticket_id => @test_ticket.display_id
                    }
      latest_note = @account.tickets.find(@test_ticket.id).notes.last
      latest_note.notable.cc_email_hash[:reply_cc].should eql latest_note.cc_emails
    end

  end

  context "For API requests" do
    before do
      @account.reload
      @account.make_current
      @agent.reload
    end

    it "must add a note to the ticket via api" do
      request.host = @account.full_domain
      http_login(@agent)
      clear_json
      test_ticket = create_ticket({:status => 2 })
      ticket_id = test_ticket.display_id
      note_params = {
        :helpdesk_note => {
          :body => Faker::Lorem.words(number: 15).join(" "),
          private: false,
          body_html: Faker::Lorem.words(number: 15).join(" ")
        }
      }
      post :note, format: :json, params: note_params.merge!({ticket_id: ticket_id }), headers: { content_type: 'application/json' }
      note_result = parse_json(response)
      expected = (response.status == 200) && compare(note_result['note'].keys.sort, APIHelper::NOTE_ATTRIBS.sort, {}).empty?
      expected.should be(true)
    end

    it "must add a note to the ticket via api without body" do
      request.host = @account.full_domain
      http_login(@agent)
      clear_json
      test_ticket = create_ticket({status: 2 })
      ticket_id = test_ticket.display_id
      note_params = {
        helpdesk_note: {
          private: false,
          body_html: Faker::Lorem.words(number: 15).join(" ")
        }
      }
      post :note, format: :json, params: note_params.merge!({ticket_id: ticket_id }), headers: { content_type: 'application/json' }
      note_result = parse_json(response)
      expected = (response.status == 200) && compare(note_result['note'].keys.sort, APIHelper::NOTE_ATTRIBS.sort, {}).empty?
      expected.should be(true)
    end

    it "must add a note with body to the ticket via api" do
      request.host = @account.full_domain
      http_login(@agent)
      clear_json
      now = (Time.now.to_f * 1000).to_i
      test_ticket = create_ticket({status: 2 })
      ticket_id = test_ticket.display_id
      note_params = {
        helpdesk_note: {
          body: Faker::Lorem.words(number: 15).join(" "),
          private: false,
          note_body_attributes:{"body":"maxime est ea natus odit esse et recusandae dolorem vel porro sequi beatae incidunt ut", body_html: "<div>#{now}</div>"}
        }
      }
      post :note, format: :json, params: note_params.merge!({:ticket_id => ticket_id }), headers: { :content_type => 'application/json' }
      note_result = parse_json(response)
      expected = (response.status == 200) && compare(note_result['note'].keys.sort,APIHelper::NOTE_ATTRIBS.sort,{}).empty?
      expected.should be(true)
    end

    it "must not add a note to the ticket via api with invalid attachment extension" do
      Config.whitelisted_attachment_extensions = { whitelisted_attachment_extensions: ['.pdf'], allow_empty_extension: false}
      Config.clear_cache_for(:whitelisted_attachment_extensions)
      request.host = @account.full_domain
      http_login(@agent)
      clear_json
      test_ticket = create_ticket({ status: 2 })
      ticket_id = test_ticket.display_id
      note_params = {
        helpdesk_note: {
          body: Faker::Lorem.paragraph,
          private: false,
          attachments: [{ resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                         description: Faker::Lorem.characters(number: 10) }]
        }
      }
      post :note, format: :json, params: note_params.merge!({ticket_id: ticket_id }), headers: { content_type: 'application/json' }
      note_result = parse_json(response)
      expect(note_result['error']). to eq('Attachments is invalid')
    ensure
      Config.clear_cache_for(:whitelisted_attachment_extensions)
      Config.destroy_whitelisted_attachment_extensions!
    end
  end

  describe "Reply to Mobihelp Ticket" do

    before do
      @account.reload
      @account.make_current
      @agent.reload
      @mobihelp_ticket = create_ticket({:status => 2, :source => 8})
      log_in(@agent)
    end

  end

  it "should throw login error when blocked user access the api via api_key" do
    @account.reload
    test_ticket = create_ticket
    user = add_test_agent
    user.blocked = true
    user.blocked_at = Time.zone.now
    user.save
    session = UserSession.find
    session.destroy
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
    post :note, format: :json, params: { reply_email: { id: "support@#{@account.full_domain}" },
                     helpdesk_note:  { note_body_attributes: { body_html: "Test note"},
                                          private: "true",
                                          source: "2"
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     ticket_id: test_ticket.display_id
                    }
    res = JSON.parse(response.body)
    res.should include({"require_login" => true})
    expect(response.status).to eq(401)
    user.blocked = false
    user.blocked_at = nil
    user.save
    log_in(@agent)
  end

  it "should throw login error when blocked user access the api via api_key - freshid account" do
    account = @account
    freshid_exception_message = ""
    skip_freshid_test_cases = false
    freshid_v2_account = nil
    begin
      freshid_v2_account = Account.where('freshid_account_id is not null').first
      freshid_v2_account = create_test_account("Freshid V2 Account", "freshid-v2-account", freshid_v2_account: true) if freshid_v2_account.nil?
      freshid_v2_account.make_current
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      skip_freshid_test_cases = true if freshid_v2_account.organisation.nil?
    rescue StandardError => e
      skip_freshid_test_cases = true
      freshid_exception_message = e.message
    end
    skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}") if skip_freshid_test_cases
    @account = freshid_v2_account
    test_ticket = create_ticket
    agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
    user = add_agent(@account, { first_name: "John", last_name: "Smith", role_ids: ["#{agent_role.id}"], email: Faker::Internet.email})
    user.blocked = true
    user.blocked_at = Time.zone.now
    user.save
    request.host = freshid_v2_account.full_domain
    @request.env["HTTP_AUTHORIZATION"] = "Basic " + Base64::encode64("#{user.email}:test1234")
    post :note, format: :json, params: { reply_email: { id: "support@#{@account.full_domain}" },
                     helpdesk_note:  { note_body_attributes: { body_html: "Test note"},
                                          private: "true",
                                          source: "2"
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     ticket_id: test_ticket.display_id
                    }
    res = JSON.parse(response.body)
    res.should include({"require_login" => true})
    expect(response.status).to eq(401)
    user.blocked = false
    user.blocked_at = nil
    user.save
  ensure
    account.make_current
    @account = account
    log_in(@agent)
  end

  it "should throw login error when blocked user access the api via api_key - freshid account with priority matrix" do
    create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
    account = @account
    freshid_exception_message = ""
    skip_freshid_test_cases = false
    freshid_v2_account = nil
    begin
      freshid_v2_account = Account.where('freshid_account_id is not null').first
      freshid_v2_account = create_test_account("Freshid V2 Account", "freshid-v2-account", freshid_v2_account: true) if freshid_v2_account.nil?
      freshid_v2_account.make_current
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      skip_freshid_test_cases = true if freshid_v2_account.organisation.nil?
    rescue StandardError => e
      skip_freshid_test_cases = true
      freshid_exception_message = e.message
    end
    skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}") if skip_freshid_test_cases
    @account = freshid_v2_account
    test_ticket = create_ticket
    agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
    user = add_agent(@account, { first_name: "John", last_name: "Smith", role_ids: ["#{agent_role.id}"], email: Faker::Internet.email})
    user.blocked = true
    user.blocked_at = Time.zone.now
    user.save
    request.host = freshid_v2_account.full_domain
    @request.env["HTTP_AUTHORIZATION"] = "Basic " + Base64::encode64("#{user.email}:test1234")
    post :note, format: :json, params: { reply_email: { id: "support@#{@account.full_domain}" },
                     helpdesk_note:  { note_body_attributes: { body_html: "Test note"},
                                          private: "true",
                                          source: "2"
                                        },
                     ticket_status: "",
                     showing: "notes",
                     since_id: "197",
                     ticket_id: test_ticket.display_id
                    }
    res = JSON.parse(response.body)
    res.should include({"require_login" => true})
    expect(response.status).to eq(401)
    user.blocked = false
    user.blocked_at = nil
    user.save
  ensure
    account.make_current
    @account = account
    log_in(@agent)
    create_priority_matrix.destroy
  end
end
