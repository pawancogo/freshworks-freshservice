require 'spec_helper'
require 'logger'

RSpec.describe EmailServiceController do
  include TicketHelper
  include Itil::ProblemHelper
  include EmailHelper
  include Itil::MultiportalHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include WorkspaceHelper

  setup :activate_authlogic

  let(:log) { StringIO.new }
  let(:logger) { Logger.new(log) }

  before(:each) do
    log_in(@agent)
    @request.env['HTTP_AUTHORIZATION'] = EMAIL_SERVICE_CONFIG[:incoming_email_api_key1]
    @request.env["HTTP_ACCEPT"] = "application/json"
    create_primary_email_config(true) if @account.primary_email_config.blank? || !@account.primary_email_config.active
    @account.reload
  end

  it 'should reply and add to existing ticket based on filtered domain condition' do
    @account.features.domain_filter.create
    $redis_alerts.sadd("DOMAIN_FILTERS:#{@account.id}", [@agent.email.split('@').last.upcase])
    name = Faker::Name.first_name
    domain = Faker::Internet.domain_word
    email = "#{name}@#{domain}.com"
    EmailConfig.upsert({to_email: "#{domain}com#{name}@#{@account.full_domain}", reply_email: email, account_id: @account.id, active: true, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
    email_config = EmailConfig.find_by(to_email: "#{domain}com#{name}@#{@account.full_domain}")

    ticket = create_ticket
    note_count = ticket.notes.count
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    post :create, format: :json, params: { envelope: { from: @agent.email, to: [email_config.to_email] }.to_json,
                    from: @agent.email,
                    to: email_config.to_email,
                    subject: "Re: [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '' }
    expect(response.status).to eq(200)
    expect(note_count + 1).to eql(ticket.reload.notes.count)
  end

  it 'should throw error when authentication failed' do
    @request.env['HTTP_AUTHORIZATION'] = "1234"
    post :create
    expect(response.status).to eq(403)
  end

  it 'should throw error when shard mapping not found' do
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}","to":["abc@test.com"]}.to_json }
    expect(response.status).to eq(404)
  end

  it 'should throw error when shard not ok' do
    shard = ShardMapping.lookup_with_domain(@account.full_domain)
    shard.update_attribute(:status, ShardMapping::STATUS_CODE[:not_found])
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}","to":["#{@account.primary_email_config.to_email}"]}.to_json }
    shard.update_attribute(:status, ShardMapping::STATUS_CODE[:ok])
    expect(response.status).to eq(404)
  end

  it 'should validate domain when domain is given' do
    post :validate_domain, params: { username: Helpdesk::EMAIL[:product_name], domain: @account.full_domain, email: @agent.email }
    response.body.should =~ /200/
    expect(response.status).to eq(200)
  end

  it 'should throw 403 if validate domain fails in authenticate request' do
    @request.env['HTTP_AUTHORIZATION'] = "1234"
    post :validate_domain, params: { username: Helpdesk::EMAIL[:product_name], domain: @account.full_domain, email: @agent.email }
    expect(response.status).to be(403)
  end

  it 'should throw 404 if domain is invalid' do
    post :validate_domain, params: { username: Helpdesk::EMAIL[:product_name], domain: 'help.fs.com', email: @agent.email }
    response.body.should =~ /domain_status/
    response.body.should =~ /404/
  end

  it 'should process email successfully' do
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}","to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: "Test ticket creation",
                    text: "test",
                    html: "test<br/>",
                    attachments: 0,
                    headers: "" }
    expect(response.status).to eq(200)
  end

  it 'should add a reply and notifies assigned agent if the agent who is also requester of the ticket replies when agent_requester_behavior redis key is enabled for the account' do
    current_account_id = @account.id
    BaseRedis.sadd('AGENT_REQUESTER_BEHAVIOUR_CHANGE', current_account_id )
    ticket = create_ticket({requester_id: @agent.id, responder_id: @agent.id})
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
    from: "#{ticket.requester.email}",
    to: "#{@account.primary_email_config.to_email}",
    subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
    html: 'test<br/>',
    text: "Replying back to email",
    attachments: 0,
    headers: '' }
    expect(response.status).to eq(200)
  ensure
    BaseRedis.srem('AGENT_REQUESTER_BEHAVIOUR_CHANGE', current_account_id )
  end

  it 'should add a reply and not notify assigned agent if the agent notification not present' do
    current_account_id = @account.id
    BaseRedis.sadd('AGENT_REQUESTER_BEHAVIOUR_CHANGE', current_account_id )
    ticket = create_ticket({requester_id: @agent.id, responder_id: @agent.id})
    allow_any_instance_of(Itil::EmailNotification).to receive(:agent_notification?).and_return(false)
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
    from: "#{ticket.requester.email}",
    to: "#{@account.primary_email_config.to_email}",
    subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
    html: 'test<br/>',
    text: "Replying back to email",
    attachments: 0,
    headers: '' }
    expect(response.status).to eq(200)
  ensure
    BaseRedis.srem('AGENT_REQUESTER_BEHAVIOUR_CHANGE', current_account_id )
  end

  it 'cc_behavior should be changed to agent_requester_behavior if redis key is set for the account' do
    current_account_id = @account.id
    BaseRedis.sadd(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE, current_account_id)
    key_enabled_accounts = BaseRedis.smembers(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE)
    expect(key_enabled_accounts).to include("#{current_account_id}")
  ensure
    BaseRedis.srem(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE, current_account_id)
  end

  it 'cc_behavior should not be changed to agent_requester_behavior if the account is removed from redis key' do
    current_account_id = @account.id
    BaseRedis.sadd(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE, current_account_id)
    expect(BaseRedis.smembers(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE)).to include("#{current_account_id}")
    BaseRedis.srem(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE, current_account_id)
    expect(BaseRedis.smembers(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE)).not_to include("#{current_account_id}")
  end

  it 'verify sender email set correctly when email sent using the requester secondary email ID where the from address in uppercase' do
    requester = add_user_with_multiple_emails(@account, 1)
    ticket_subject = "Test ticket - #{Time.zone.now}"
    req_secondary_email = requester.user_emails.find { |ue| !ue.primary_role }.email
    post :create, format: :json, params: { envelope: {"from":"#{req_secondary_email.upcase}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{req_secondary_email.upcase}",
                    to: "#{@account.primary_email_config.to_email.upcase}",
                    subject: ticket_subject,
                    text: 'test',
                    html: 'test',
                    attachments: 0,
                    headers: ''}
    expect(response.status).to eq(200)
    ticket = @account.reload.tickets.find_by(subject: ticket_subject)
    expect(ticket.sender_email).to eq(req_secondary_email)
  end

  it 'should process email successfully with html has only malicious content' do
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: "Test ticket creation",
                    text: "test",
                    html: "<script>alert('Hi')</script>",
                    attachments: 0,
                    headers: "" }
    expect(response.status).to eq(200)
  end

  it 'should process email successfully with html has only malicious content and sanitize exception raised' do
    allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:sanitize_html_content).and_raise(SystemStackError)
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: "Test ticket creation",
                    text: "test",
                    html: "<script>alert('Hi')</script>",
                    attachments: 0,
                    headers: "" }
    expect(response.status).to eq(200)
  end

  it 'should process email successfully with html has only malicious content and sanitize generic exception raised' do
    allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:sanitize_html_content).and_raise(StandardError)
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: "Test ticket creation",
                    text: "test",
                    html: "<script>alert('Hi')</script>",
                    attachments: 0,
                    headers: "" }
    expect(response.status).to eq(200)
  end

  it 'should process email successfully with html has only malicious content and text params has empty' do
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: "Test ticket creation",
                    text: "",
                    html: "<script>alert('Hi')</script>",
                    attachments: 0,
                    headers: "" }
    expect(response.status).to eq(200)
  end

  it 'should process email and add to existing ticket based on hidden identifier span title' do
    ticket = create_ticket
    ticket_note_count = ticket.notes.count
    expect(Rails.logger).to receive(:tagged).with("EMAIL-THREADING").twice
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: ticket.subject,
                    text: "Replying back to email",
                    html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<a href=\"https://www.freshworks.com/freshservice/?utm_source=email&amp;utm_medium=referral&amp;utm_campaign=freemium\" target=\"_blank\">Test powered by Freshservice</a>\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{ticket.human_display_id}:#{@account.id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                    attachments: 0,
                    headers: '' }
    expect(response.status).to eq(200)
    expect(ticket_note_count + 1).to eq(ticket.notes.count)
  end

  it 'should process email and add to create ticket no ticket found for identifier span present in header' do
    ticket = create_ticket
    rand_display_id = 2343432545365
    ticket_note_count = ticket.notes.count
    expect(Rails.logger).to receive(:tagged).with("EMAIL-THREADING").once
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                           from: "#{@agent.email}",
                                           to: "#{@account.primary_email_config.to_email}",
                                           subject: ticket.subject,
                                           text: "Replying back to email",
                                           html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<a href=\"https://www.freshworks.com/freshservice/?utm_source=email&amp;utm_medium=referral&amp;utm_campaign=freemium\" target=\"_blank\">Test powered by Freshservice</a>\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{rand_display_id}:#{@account.id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                           attachments: 0,
                                           headers: '' }
    expect(response.status).to eq(200)
    expect(ticket_note_count).to eq(ticket.notes.count)
  end

  context 'when reply is received for MI tickets' do
    before { Current::MajorIncident.mim_event! }

    it 'should process email and add to existing MI ticket based on subject' do
      ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
      ticket_note_count = ticket.notes.count
      expect(Rails.logger).to receive(:tagged).with("EMAIL-THREADING").twice
      post :create, format: :json, params: {
                        envelope: {
                          from: @agent.email,
                          to: [@account.primary_email_config.to_email]
                        }.to_json,
                        from: @agent.email,
                        to: @account.primary_email_config.to_email,
                        subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
                        text: 'Replying back to MI email',
                        html: 'Replying back to MI email',
                        attachments: 0,
                        headers: ''
                      }
      expect(response).to have_http_status(:ok)
      expect(ticket.notes.count).to eq(ticket_note_count + 1)
    end

    it 'should process email and add to existing MI ticket based on hidden identifier span title' do
      ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
      ticket_note_count = ticket.notes.count
      post :create, format: :json, params: {
                        envelope: {
                          from: @agent.email,
                          to: [@account.primary_email_config.to_email]
                        }.to_json,
                        from: @agent.email,
                        to: @account.primary_email_config.to_email,
                        subject: ticket.subject,
                        text: 'Replying back to MI email',
                        html: "<div dir=\"ltr\">Replying back to MI email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<a href=\"https://www.freshworks.com/freshservice/?utm_source=email&amp;utm_medium=referral&amp;utm_campaign=freemium\" target=\"_blank\">Test powered by Freshservice</a>\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{@account.ticket_id_delimiter}#{ticket.human_display_id}]:#{@account.id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                        attachments: 0,
                        headers: ''
                      }
      expect(response).to have_http_status(:ok)
      expect(ticket.notes.count).to eq(ticket_note_count + 1)
    end
  end

  it 'should add  a private note if anyone from forward cc thread replies via email when redis key is enabled' do
    cc_email = random_email
    $redis_others.set((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}), true)
    ticket = create_ticket({fwd_emails:[@agent.email]})
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
      from: "#{@agent.email}",
      to: "#{@account.primary_email_config.to_email}",
      cc: "#{cc_email}",
      subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
      html: 'test<br/>',
      text: "Replying back to email",
      attachments: 0,
      headers: ''
    }
    expect(ticket.notes.last.private).to be(true)

    post :create, format: :json, params: { envelope: {"from":"#{cc_email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
      from: "#{cc_email}",
      to: "#{@account.primary_email_config.to_email}",
      subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
      html: 'test<br/>',
      text: "Replying back to email",
      attachments: 0,
      headers: ''
    }
    expect(response.status).to eq(200)
    expect(ticket.notes.last.private).to be(true)
  ensure
    $redis_others.del((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}))
  end

  it 'should not add  a private note if anyone from forward cc thread replies via email when redis key is not enabled' do
    cc_email = random_email
    $redis_others.del((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}))
    ticket = create_ticket({fwd_emails:[@agent.email]})
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
      from: "#{@agent.email}",
      to: "#{@account.primary_email_config.to_email}",
      cc: "#{cc_email}",
      subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
      html: 'test<br/>',
      text: "Replying back to email",
      attachments: 0,
      headers: ''
    }
    expect(ticket.notes.last.private).to be(true)

    post :create, format: :json, params: { envelope: {"from":"#{cc_email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
      from: "#{cc_email}",
      to: "#{@account.primary_email_config.to_email}",
      cc: "#{random_email}",
      subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
      html: 'test<br/>',
      text: "Replying back to email",
      attachments: 0,
      headers: ''
    }
    expect(response.status).to eq(200)
    expect(ticket.notes.last.private).to be(false)
  ensure
    $redis_others.del((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}))
  end

  it 'should not add a private note if the ticket is forwarded to requester of the ticket and requester replies when redis key is enabledd' do
    $redis_others.set((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}), true)
    ticket = create_ticket
    ticket.cc_email_hash[:fwd_emails] = [ticket.requester.email]
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
    from: "#{ticket.requester.email}",
    to: "#{@account.primary_email_config.to_email}",
    cc: "#{@agent.email}",
    subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
    html: 'test<br/>',
    text: "Replying back to email",
    attachments: 0,
    headers: '' }
    expect(response.status).to eq(200)
    expect(ticket.notes.last.private).to be(false)
  ensure
    $redis_others.del((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}))
  end

  it 'should not add  a private note if a requester is included in the forward thread when redis key is enabled' do
    $redis_others.set((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}), true)
    ticket = create_ticket({fwd_emails:[@agent.email]})
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
    from: "#{@agent.email}",
    to: "#{@account.primary_email_config.to_email}",
    cc: "#{ticket.requester.email}",
    subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
    html: 'test<br/>',
    text: "Replying back to email",
    attachments: 0,
    headers: '' }
    expect(response.status).to eq(200)
    expect(ticket.notes.last.private).to be(false)
  ensure
    $redis_others.del((Itil::RedisKeys::ADD_FWD_CC % {account_id: Account.current.id}))
  end

  it 'should process email and add to existing ticket based on hidden identifier span id fdtktid when feature is disabled' do
    @account.clear_skip_ticket_from_id_span!
    ticket = create_ticket
    ticket_note_count = ticket.notes.count
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: ticket.subject,
                    text: "Replying back to email",
                    html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<a href=\"https://www.freshworks.com/freshservice/?utm_source=email&amp;utm_medium=referral&amp;utm_campaign=freemium\" target=\"_blank\">Test powered by Freshservice</a>\r\n\r\n\r\n<span style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{ticket.human_display_id}:#{@account.id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                    attachments: 0,
                    headers: '' }
    expect(response.status).to eq(200)
    expect(ticket_note_count + 1).to eq(ticket.notes.count)
  end

  it 'should process email but not add to existing ticket based on hidden identifier span id fdtktid when feature is enabled' do
    @account.enable_skip_ticket_from_id_span!
    ticket = create_ticket
    ticket_note_count = ticket.notes.count
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: ticket.subject,
                    text: "Replying back to email",
                    html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<a href=\"https://www.freshworks.com/freshservice/?utm_source=email&amp;utm_medium=referral&amp;utm_campaign=freemium\" target=\"_blank\">Test powered by Freshservice</a>\r\n\r\n\r\n<span style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{ticket.human_display_id}:#{@account.id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                    attachments: 0,
                    headers: '' }
    expect(response.status).to eq(200)
    expect(ticket_note_count).to eq(ticket.notes.count)
  ensure
    @account.clear_skip_ticket_from_id_span!
  end

  it 'should strip id and class from ticket description when created through email' do
    allow_any_instance_of(Account).to receive(:transform_description_line_break?).and_return(true)
    subject = "Test ticket creation #{(Time.now.to_f * 1000).to_i}"
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: subject,
                    text: "test",
                    html: "<div class='small' id='uniq'>description text </div>",
                    attachments: 0,
                    headers: "" }
    ticket = @account.reload.tickets.find_by(subject: subject)
    expect(response.status).to eq(200)
    expect(ticket.description_html).to be_eql("<div>description text </div>\n<br>")
  ensure
    ticket&.destroy
  end

  it 'should use html relaxed when body clean fails while sanitizing ticket description when created through email' do
    subject = "Test ticket creation #{(Time.now.to_f * 1000).to_i}"
    description = "<html><style> h1 {color:red;}</style><div class='small' id='uniq'>description text </div></html>"
    html_relaxed_saitized_desription = "<div class=\"small\" id=\"uniq\">description text </div>"
    allow(Sanitize).to receive(:clean).and_return(html_relaxed_saitized_desription)
    allow(Sanitize).to receive(:clean).with(anything, Sanitize::CustomConfig::BODY_WHITELIST).and_raise('Exception')
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: subject,
                    text: "test",
                    html: description,
                    attachments: 0,
                    headers: "" }
    ticket = @account.reload.tickets.find_by(subject: subject)
    expect(response.status).to eq(200)
    expect(ticket.description_html).to be_eql(html_relaxed_saitized_desription)
  end

  it 'should not create ticket when from email and to email are same and verify send alert email' do
    @account.enable_er_email_contact_code!
    expect_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:send_contact_code_notification).once
    ticket_subject = "Test ticket creation - #{Time.zone.now}"
    post :create, format: :json, params: { envelope: {"from":"#{@account.primary_email_config.reply_email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@account.primary_email_config.reply_email}",
                    to: "#{@account.primary_email_config.reply_email}",
                    subject: ticket_subject,
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: ''}
    expect(response.status).to eq(200)
    expect(@account.reload.tickets.find_by(subject: ticket_subject)).to be_nil
  ensure
    @account.clear_er_email_contact_code!
  end

  it 'should not create ticket if any domain restriction in place and verify send alert email' do
    @account.enable_er_email_contact_code!
    allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:has_valid_domain?).and_return(false)
    expect_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:send_contact_code_notification).once
    ticket_subject = "Test ticket creation - #{Time.zone.now}"
    post :create, format: :json, params: { envelope: {"from": "#{Faker::Internet.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{Faker::Internet.email}",
                    to: "#{@account.primary_email_config.reply_email}",
                    subject: ticket_subject,
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: ''}
    expect(response.status).to eq(200)
    expect(@account.reload.tickets.find_by(subject: ticket_subject)).to be_nil
  ensure
    @account.clear_er_email_contact_code!
  end

  it 'should skip processing the internal notification email for ticket creation failure and avoid sending any alert email' do
    @account.enable_er_email_contact_code!
    expect_any_instance_of(Helpdesk::Email::IncomingEmailHandler).not_to receive(:send_contact_code_notification)
    ticket_subject = 'Email could not be converted to a ticket'
    post :create, format: :json, params: { envelope: {"from":"#{@account.primary_email_config.reply_email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@account.primary_email_config.reply_email}",
                    to: "#{@account.primary_email_config.reply_email}",
                    subject: ticket_subject,
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '',
                    message_id: "<#{Mail.random_tag}.#{::Socket.gethostname}@#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}>"
                  }
    expect(response.status).to eq(200)
    expect(@account.reload.tickets.find_by(subject: ticket_subject)).to be_nil
  ensure
    @account.clear_er_email_contact_code!
  end

  it 'should skip processing the internal notification email for ticket creation failure and avoid sending any alert email when domain restrictions are in place' do
    @account.enable_er_email_contact_code!
    allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:has_valid_domain?).and_return(false)
    expect_any_instance_of(Helpdesk::Email::IncomingEmailHandler).not_to receive(:send_contact_code_notification)
    ticket_subject = 'Email could not be converted to a ticket'
    post :create, format: :json, params: { envelope: {"from": "#{Faker::Internet.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{Faker::Internet.email}",
                    to: "#{@account.primary_email_config.reply_email}",
                    subject: ticket_subject,
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '',
                    message_id: "<#{Mail.random_tag}.#{::Socket.gethostname}@#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}>"
                  }
    expect(response.status).to eq(200)
    expect(@account.reload.tickets.find_by(subject: ticket_subject)).to be_nil
  ensure
    @account.clear_er_email_contact_code!
  end

  it 'should create a ticket in existing ticket when email_config email is in BCC' do
    subject = 'Test ticket creation via BCC'
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "sample@freshservice.com",
                    bcc: "#{@account.primary_email_config.to_email}",
                    subject: subject,
                    text: "test",
                    html: "test<br/>",
                    attachments: 0,
                    headers: "" }
    expect(response.status).to eq(200)
    ticket = @account.reload.tickets.find_by(subject: subject)
    expect(ticket.cc_email[:tkt_bcc]).to eql [@account.primary_email_config.to_email]
  ensure
    ticket&.destroy
  end
  
  it 'should create a private note in existing ticket if references contains private' do
    subject = "Test ticket creation for private note addition created by #{Time.now}"
    expect(Rails.logger).to receive(:tagged).with("EMAIL-THREADING").thrice
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: subject,
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '',
                    message_id: '<abcd>'}
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: 'Test private note add in exisitng ticket',
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '',
                    references: "<abcd><abcd@private_note.#{AppConfig['base_domain'][Rails.env]}>"}
    expect(response.status).to eq(200)
    ticket = @account.reload.tickets.find_by(subject: subject)
    expect(ticket.notes[0].private).to be true
  end

  it 'should not create a private note in existing ticket if references contains private but from user not authorize' do
    subject = "Test ticket creation for private note addition created by #{Time.zone.now}"
    subject2 = "Another ticket creation for test"
    expect(Rails.logger).to receive(:tagged).with("EMAIL-THREADING").once
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                           from: "#{@agent.email}",
                                           to: "#{@account.primary_email_config.to_email}",
                                           subject: subject,
                                           text: 'test',
                                           html: 'test<br/>',
                                           attachments: 0,
                                           headers: '',
                                           message_id: '<abcd>'}
    post :create, format: :json, params: { envelope: {"from":"#{Faker::Internet.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                           from: "#{Faker::Internet.email}",
                                           to: "#{@account.primary_email_config.to_email}",
                                           subject: subject2,
                                           text: 'test',
                                           html: 'test<br/>',
                                           attachments: 0,
                                           headers: '',
                                           references: "<abcd><abcd@private_note.#{AppConfig['base_domain'][Rails.env]}>"}
    expect(response.status).to eq(200)
    ticket2 = @account.reload.tickets.find_by(subject: subject2)
    expect(ticket2.present?).to be(true)
  end

  it 'should retrun successfully when agent forwarding is enabled and user is nil' do
    @account.reload
    @account.make_current
    blocked_user = add_new_user(@account, {blocked: true})
    allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:orig_email_from_text).and_return({email: blocked_user.email, name: blocked_user.name})
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: 'Test ticket creation',
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '' }
    expect(response.status).to eq(200)
  end

  it 'should execute the priority, impact, urgency email commands' do
    @account.features.priority_matrix.destroy
    @account.reload
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: 'Test ticket creation',
                    text: %(\n#{@account.email_cmds_delimeter} "priority":"Urgent", "impact":"MEDIUM", "urgency":"HiGh" #{@account.email_cmds_delimeter} \n),
                    html: %(\n#{@account.email_cmds_delimeter} "priority":"Urgent", "impact":"MEDIUM", "urgency":"HiGh" #{@account.email_cmds_delimeter} \n),
                    attachments: 0,
                    headers: '' }
    expect(response.status).to eq(200)
    ticket = @account.reload.tickets.last
    ticket.priority.should eql TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
    ticket.impact.should eql TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium]
    ticket.urgency.should eql TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]
  ensure
    @account.reload.features.priority_matrix.create
  end

  it 'should execute assign ticket to agent email commands' do
    ticket_subject = "Test ticket #{Time.zone.now}"
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{@account.primary_email_config.to_email}",
                    subject: ticket_subject,
                    text: %(\n#{@account.email_cmds_delimeter} "agent":"#{@agent.name}" #{@account.email_cmds_delimeter} \n),
                    html: %(\n#{@account.email_cmds_delimeter} "agent":"#{@agent.name}" #{@account.email_cmds_delimeter} \n),
                    attachments: 0,
                    headers: '' }
    expect(response.status).to eq(200)
    ticket = @account.reload.tickets.find_by(subject: ticket_subject)
    ticket.responder_id.should eql @agent.id
  end

  it 'should apply correct sla when ticket is created with group and department' do
    domain_name = Faker::Name.first_name
    domain = Faker::Internet.domain_word
    reply_email = "#{domain_name}@#{domain}.com"
    to_email = "#{domain}com#{domain_name}@#{@account.full_domain}"
    allow(ApplicationHelper).to receive(:msp_enabled?).and_return(true)
    @controller = Admin::EmailConfigsController.new
    post :create, params: { email_config: { name: Faker::Name.name,
                                    reply_email: reply_email,
                                    group_id: @account.groups.first.id,
                                    to_email: to_email,
                                    department_id: @account.departments.first.id,
                                    smtp_mailbox_attributes: {_destroy: '1'},
                                    imap_mailbox_attributes: {_destroy: '1', delete_from_server: '0'}
                                  }
                  }
    email_config = @account.all_email_configs.find_by(reply_email: reply_email)
    email_config.primary_role = 1
    email_config.active = 1
    email_config.save
    expect(email_config.group_id).to eql(@account.groups.first.id)

    @controller = Helpdesk::SlaPoliciesController.new
    post :create, params: { helpdesk_sla_policy: { name: 'Sla Policy - email Spec', id: '', description: Faker::Lorem.paragraph, datatype: {ticket_type: 'text'},
                                          conditions: {'all': [ { name: 'department_id', operator: 'includes', value: [@account.departments.first.id], evaluate_on: 'ticket' },
                                                                { name: 'group_id', operator: 'includes', value: [@account.groups.first.id], evaluate_on: 'ticket' }
                                                              ]
                                                      }.to_json
                                                  },
                    SlaDetails: {'0' => {name: 'SLA for urgent priority', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
                                    '1' => {name: 'SLA for high priority', priority: 3, response_time: 7200, resolution_time: 7200, override_bhrs: false},
                                    '2' => {name: 'SLA for medium priority', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
                                    '3' => {name: 'SLA for low priority', priority: 1, response_time: 7200, resolution_time: 7200, override_bhrs: false}},
                    select: {'0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}}
                  }
    sla_policy = @account.reload.sla_policies.find_by(name: 'Sla Policy - email Spec')
    @controller = EmailServiceController.new
    subject = 'Test sla application for ticket with group and department'
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{to_email}",
                    subject: subject,
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '',
                    message_id: '<abcd>'}
    expect(response.status).to eq(200)
    ticket = @account.reload.tickets.where(subject: subject).last
    expect(ticket.sla_policy_id).to eq(sla_policy.id)
  end

  it 'should apply correct sla when ticket is created with group only' do
    domain_name = Faker::Name.first_name
    domain = Faker::Internet.domain_word
    reply_email = "#{domain_name}@#{domain}.com"
    to_email = "#{domain}com#{domain_name}@#{@account.full_domain}"
    allow(ApplicationHelper).to receive(:msp_enabled?).and_return(true)
    @controller = Admin::EmailConfigsController.new
    post :create, params: { email_config: { name: Faker::Name.name,
                                    reply_email: reply_email,
                                    group_id: @account.groups.first.id,
                                    to_email: to_email,
                                    smtp_mailbox_attributes: {_destroy: '1'},
                                    imap_mailbox_attributes: {_destroy: '1', delete_from_server: '0'}
                                  }
                  }
    email_config = @account.all_email_configs.find_by(reply_email: reply_email)
    email_config.primary_role = 1
    email_config.active = 1
    email_config.save
    expect(email_config.group_id).to eql(@account.groups.first.id)

    @controller = Helpdesk::SlaPoliciesController.new
    post :create, params: { helpdesk_sla_policy: { name: 'Sla Policy - email Spec', id: '', description: Faker::Lorem.paragraph, datatype: {ticket_type: 'text'},
                                          conditions: {'all': [
                                                                { name: 'group_id', operator: 'includes', value: [@account.groups.first.id], evaluate_on: 'ticket' }
                                                              ]
                                                      }.to_json
                                        },
                    SlaDetails: {'0' => {name: 'SLA for urgent priority', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
                                    '1' => {name: 'SLA for high priority', priority: 3, response_time: 7200, resolution_time: 7200, override_bhrs: false},
                                    '2' => {name: 'SLA for medium priority', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
                                    '3' => {name: 'SLA for low priority', priority: 1, response_time: 7200, resolution_time: 7200, override_bhrs: false}},
                    select: {'0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}}
                  }
    sla_policy = @account.reload.sla_policies.find_by(name: 'Sla Policy - email Spec')
    @controller = EmailServiceController.new
    subject = 'Test sla application for ticket with group and department'
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{to_email}",
                    subject: subject,
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '',
                    message_id: '<abcd>'}
    expect(response.status).to eq(200)
    ticket = @account.reload.tickets.where(subject: subject).last
    expect(ticket.sla_policy_id).to eq(sla_policy.id)
  end

  it 'should apply correct sla when ticket is created with department only' do
    domain_name = Faker::Name.first_name
    domain = Faker::Internet.domain_word
    reply_email = "#{domain_name}@#{domain}.com"
    to_email = "#{domain}com#{domain_name}@#{@account.full_domain}"
    allow(ApplicationHelper).to receive(:msp_enabled?).and_return(true)
    @controller = Admin::EmailConfigsController.new
    post :create, params: { email_config: { name: Faker::Name.name,
                                    reply_email: reply_email,
                                    group_id: '',
                                    to_email: to_email,
                                    department_id: @account.departments.first.id,
                                    smtp_mailbox_attributes: {_destroy: '1'},
                                    imap_mailbox_attributes: {_destroy: '1', delete_from_server: '0'}
                                  }
                  }
    email_config = @account.all_email_configs.find_by(reply_email: reply_email)
    email_config.primary_role = 1
    email_config.active = 1
    email_config.save
    expect(email_config.department_id).to eql(@account.departments.first.id)

    @controller = Helpdesk::SlaPoliciesController.new
    post :create, params: { helpdesk_sla_policy: { name: 'Sla Policy - email Spec', id: '', description: Faker::Lorem.paragraph, datatype: {ticket_type: 'text'},
                                          conditions: {'all': [ { name: 'department_id', operator: 'includes', value: [@account.departments.first.id], evaluate_on: 'ticket' }
                                                              ]
                                                      }.to_json
                                        },
                    SlaDetails: {'0' => {name: 'SLA for urgent priority', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
                                    '1' => {name: 'SLA for high priority', priority: 3, response_time: 7200, resolution_time: 7200, override_bhrs: false},
                                    '2' => {name: 'SLA for medium priority', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
                                    '3' => {name: 'SLA for low priority', priority: 1, response_time: 7200, resolution_time: 7200, override_bhrs: false}},
                    select: {'0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}}
                  }
    sla_policy = @account.reload.sla_policies.find_by(name: 'Sla Policy - email Spec')
    @controller = EmailServiceController.new
    subject = 'Test sla application for ticket with department only'
    post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{to_email}"]}.to_json,
                    from: "#{@agent.email}",
                    to: "#{to_email}",
                    subject: subject,
                    text: 'test',
                    html: 'test<br/>',
                    attachments: 0,
                    headers: '',
                    message_id: '<abcd>'}
    expect(response.status).to eq(200)
    ticket = @account.reload.tickets.where(subject: subject).last
    expect(ticket.sla_policy_id).to eq(sla_policy.id)
  end

  describe 'Tests with reply to based tickets feature' do

    before_all { @account.reload.features.reply_to_based_tickets.create }

    it 'should create ticket with correct requester if the reply to email is spoofed' do
      id1, id2 = random_email, random_email
      params = new_email({email_config: @account.primary_email_config.reply_email, reply: "#{id1} <#{id2}>", from: "#{id2}"})
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.requester.email).to eq(id2)
    ensure
      ticket&.destroy
    end

    it 'should create ticket with proper requester name and email based on reply to address name and email' do
      name, email = Faker::Lorem.words(number: 2).join(', '), random_email
      params = new_email({email_config: @account.primary_email_config.reply_email, reply: "#{name} <#{email}>", from: email})
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.requester.email).to eq(email)
    ensure
      ticket&.destroy
    end

    it 'should create ticket with proper requester based on reply to email address alone' do
      email = random_email
      params = new_email({email_config: @account.primary_email_config.reply_email, reply: email, from: email})
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.requester.email).to eq(email)
    ensure
      ticket&.destroy
    end

  end

  describe 'Tests without reply to based tickets feature' do

    it 'should create ticket with correct requester if the from email is spoofed' do
      id1, id2 = random_email, random_email
      params = new_email({email_config: @account.primary_email_config.reply_email, from: "#{id1} <#{id2}>"})
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.requester.name).to eq(id1)
      expect(ticket.requester.email).to eq(id2)
    ensure
      ticket&.destroy
    end

    # Negative test case to cover the code coverage and I think from the email client we can't send the email with invalid email id
    it 'should create ticket using name as email address if the from email address is invalid' do
      # Taking from address like : name_as_valid_email_id <invalid_email>
      name = 'help@freshservice.com'
      invalid_email = 'support@@@freshservice.com'
      params = new_email({email_config: @account.primary_email_config.reply_email, from: "#{name} <#{invalid_email}>"})
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.requester.email).to eq(name)
    ensure
      ticket&.destroy
    end

    it 'should create ticket with proper requester name and email based on from address name and email' do
      name, email = Faker::Lorem.words(number: 2).join(', '), random_email
      params = new_email({email_config: @account.primary_email_config.reply_email, from: "#{name} <#{email}>"})
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect("#{ticket.requester.last_name}, #{ticket.requester.first_name}").to eq(name)
      expect(ticket.requester.email).to eq(email)
    ensure
      ticket&.destroy
    end

    it 'should create ticket with proper requester based on from email address alone' do
      email = random_email
      params = new_email({email_config: @account.primary_email_config.reply_email, from: email})
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.requester.email).to eq(email)
    ensure
      ticket&.destroy
    end

    it 'should create ticket based on the to email address when envelope is nil' do
      params = new_email({from: random_email})
      email_config = @account.primary_email_config
      params[:to] = "#{email_config.name} <#{email_config.reply_email}>"
      params.delete(:envelope)
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.to_email).to eq(email_config.reply_email)
      expect(ticket.requester.email).to eq(params[:from])
    ensure
      ticket&.destroy
    end

    it 'should create ticket when passing from email address is invalid but envelope from is valid' do
      invalid_email = random_email.gsub('@', '@@')
      valid_email = random_email
      params = new_email({email_config: @account.primary_email_config.reply_email, from: invalid_email})
      params[:envelope] = params[:envelope].gsub(invalid_email, valid_email)
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.requester.email).to eq(valid_email)
    ensure
      ticket&.destroy
    end

    it 'should create ticket with multiple to and cc emails' do
      cc_emails = "#{random_email},#{random_email},#{random_email}"
      to_emails = "#{random_email},#{random_email},#{random_email}"
      params = new_email({email_config: @account.primary_email_config.reply_email, from: random_email})
      params[:to] = "#{@account.primary_email_config.reply_email},#{to_emails}"
      params[:cc] = cc_emails
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.requester.email).to eq(params[:from])
      expect(ticket.cc_email[:tkt_cc]).to eq(cc_emails.split(','))
      expect(ticket.cc_email[:cc_emails]).to eq(to_emails.split(',') + cc_emails.split(','))
      expect(ticket.to_emails).to eq(params[:to].split(','))
    ensure
      ticket&.destroy
    end

    it 'should not create ticket with morethan max cc email count' do
      cc_emails = []
      (TicketConstants.max_email_count + 1).times { |i| cc_emails << "abc#{i}@example.com" }
      params = new_email({email_config: @account.primary_email_config.reply_email, from: random_email})
      params[:to] = "#{@account.primary_email_config.reply_email}"
      params[:cc] = cc_emails.join(',')
      post :create, params: params
      expect(response.status).to eq(200)
      expect(@account.reload.tickets.find_by(subject: params[:subject])).to be_nil
    end

    it 'should not throw 500 if failure while saving ticket' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save!).and_raise(ActiveRecord::Rollback)
      params = new_email({email_config: @account.primary_email_config.reply_email, from: random_email})
      params[:to] = "#{@account.primary_email_config.reply_email}"
      post :create, params: params
      expect(response.status).to eq(200)
    end

    it 'should render email service template' do
      allow(Account).to receive(:current).and_return(@account)
      get :new, format: 'html'
      response.should render_template 'email_service/new'
    end

    it 'should retrun successfully when raise any exception' do
      params = new_email({email_config: @account.primary_email_config.reply_email, from: Faker::Internet.email })
      allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:add_to_or_create_ticket).and_raise(EmailHelper::NokogiriTimeoutError)
      allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to(receive(:check_duplicate_email).and_return(false))
      post :create, params: params
      expect(response.status).to be(200)
    end

    it 'should return successfully when raise any exception, #via service' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to(receive(:check_duplicate_email).and_return(false))
      params = new_email({email_config: @account.primary_email_config.reply_email, from: Faker::Internet.email })
      allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:add_to_or_create_ticket).and_raise(EmailHelper::NokogiriTimeoutError)
      post :create, params: params
      expect(response.status).to be(200)
    end

    it 'should return conflict status when email is in processing' do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:esm_ws_email_collab_v1?).and_return(true)
      allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:check_or_store_duplicate_email_ws_context).and_raise(Helpdesk::Email::IncomingEmailHandler::IncomingEmailConflictError)
      params = new_email({email_config: @account.primary_email_config.reply_email, from: Faker::Internet.email })
      post :create, params: params
      expect(response.status).to eq(409)
    end

    it 'should successfully fetch the account details for valid account id' do
      post :account_details, params: { account_id: @account.id }
      expect(response.status).to eq(200)
      response = JSON.parse(@response.body).deep_symbolize_keys
      response.delete(:created_at)
      expected_response = {
        subscription_type: @account.subscription_from_cache.state,
        mrr: @account.subscription.cmrr,
        signup_score: @account.conversion_metric&.spam_score,
        account_domain: @account.full_domain
      }
      expect(response).to eql(expected_response)
    end

    it 'should not fetch the account details for invalid account id' do
      post :account_details, params: { account_id: -@account.id }
      expect(response.status).to eq(200)
      response = JSON.parse(@response.body).deep_symbolize_keys
      expected_response = {
        created_at: nil,
        subscription_type: nil,
        mrr: nil,
        signup_score: nil,
        account_domain: nil
      }
      expect(response).to eql(expected_response)
    end

    it 'should create ticket with attachments and attachment filename contains invalid utf 8 special characters' do
      params = new_email({email_config: @account.primary_email_config.reply_email, from: random_email})
      params[:to] = "#{@account.primary_email_config.reply_email}"
      file = fixture_file_upload('image33kb.jpg', 'image/jpg')
      params[:attachment1] = file
      params[:attachments] = 1
      params[:x_attachment_api_enabled] = false
      post :create, params: params
      expect(response.status).to eq(200)
      ticket = @account.reload.tickets.find_by(subject: params[:subject])
      expect(ticket.attachments.length).to eq(1)
      expect(ticket.attachments[0].content_file_name).to eq('image33kb.jpg')
    ensure
      ticket&.destroy
    end

    it 'should not throw 500 if failure while creating ticket note' do
      tkt = create_ticket
      subject = "Re: #{tkt.subject} - [#INC-#{tkt.display_id}]"
      text = Faker::Lorem.characters(number: 30)
      allow_any_instance_of(Helpdesk::Note).to receive(:save!).and_raise(ActiveRecord::Rollback)
      post :create, params: { envelope: { from: @agent.email, to: [@account.primary_email_config.to_email] }.to_json,
        from: @agent.email,
        to: @account.primary_email_config.to_email,
        subject: subject,
        text: text,
        html: text,
        headers: '' }, format: :json
      expect(response.status).to eq(200)
    end

    it 'should not create duplicate ticket note if email is already processed' do
      tkt = create_ticket
      text = Faker::Lorem.characters(number: 30)
      params = { envelope: { from: @agent.email, to: [@account.primary_email_config.to_email] }.to_json,
        from: @agent.email,
        to: @account.primary_email_config.to_email,
        subject: "Re: #{tkt.subject} - [#INC-#{tkt.display_id}]",
        text: text,
        html: text,
        headers: '',
        message_id: '<abcd>'
      }
      allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:check_duplicate_email).and_return(false)
      post :create, params: params, format: :json
      ticket_note_count = tkt.notes.count
      allow_any_instance_of(Helpdesk::Email::IncomingEmailHandler).to receive(:check_duplicate_email).and_return(true)
      post :create, params: params
      expect(response.status).to eq(200)
      expect(ticket_note_count).to eq(tkt.notes.count)
    end

    it 'should not throw 500 if the existing SR ticket cc email is nil' do
      sr_tkt = FactoryBot.create(:ticket,
        account_id: @account.id,
        subject: 'Request for Andrea : Logitech Wireless Mouse',
        status: Ticket::TicketField::TicketStatus::OPEN,
        source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
        priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
        ticket_type: 'Service Request',
        cc_email: nil,
        requester_id: @account.all_users.find_by(email: 'andrea@freshservice.com')&.id
      )
      from_email = random_email
      subject = "Re: #{sr_tkt.subject} - [#SR-#{sr_tkt.display_id}]"
      text = Faker::Lorem.characters(number: 30)
      post :create, format: :json, params: { envelope: { from: from_email, to: [@account.primary_email_config.to_email] }.to_json,
        from: from_email,
        to: @account.primary_email_config.to_email,
        subject: subject,
        text: text,
        html: text,
        headers: ''
      }
      expect(response.status).to eq(200)
      expect(@account.tickets.find_by(subject: subject)).not_to be_nil
    end
  end

  describe 'Tests for Email via approval to service request and CAB' do

    before(:each) do
      @change = create_change
    end

    it 'should not approve/reject the approval when approval is not present' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id + 1}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
    end

    it 'Should create private note when replied via email for existing change ' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
      subject = "xxxxxx"
      @change.notes.destroy
      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Sample note\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> Added a note . Take a look.\r\n> *Change URL : *https://#{@account.full_domain}/itil/changes/#{@change.display_id} *Subject : * #{@change.subject} *Requester : * test test <#{@change.requester.email}> -*\r\n> *Note content:*\r\n> sample note\r\n> line of the email.\r\n>[#CHN-#{@change.display_id}]:#{@account.id}:fs\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Sample note</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{@change.display_id}:#{@account_id}:fs</span>\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#CHN-#{@change.display_id}]:#{@account.id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      references: "<xxxxxxxxxxx.workers-xxxxxx@private_note.xxxxx.com>",
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(@change.notes.any?).to be(true)
      expect(@change.notes.first.private).to be(true)
    end

    it 'Should create a public note when replied via email for existing change' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
      subject = "xxxxxx"
      @change.notes.destroy
      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Sample note\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> Added a note . Take a look.\r\n> *Change URL : *https://#{@account.full_domain}/itil/changes/#{@change.display_id} *Subject : * #{@change.subject} *Requester : * test test <#{@change.requester.email}> -*\r\n> *Note content:*\r\n> sample note\r\n> line of the email.\r\n>[#CHN-#{@change.display_id}]:#{@account.id}:fs\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Sample note</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{@change.display_id}:#{@account_id}:fs</span>\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#CHN-#{@change.display_id}]:#{@account.id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(@change.notes.any?).to be(true)
      expect(@change.notes.first.private).to be(nil)
    end

    it 'should create a public note when agent replied via email and requester of change is part of a to recipient for existing change ' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
      subject = "xxxxxx"
      @change.notes.destroy
      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}", @change.requester.email]}.to_json,
                                             from: "#{@agent.email}",
                                             to: "#{@account.primary_email_config.to_email}, #{@change.requester.email}",
                                             subject: subject,
                                             text: "Sample note\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> Added a note . Take a look.\r\n> *Change URL : *https://#{@account.full_domain}/itil/changes/#{@change.display_id} *Subject : * #{@change.subject} *Requester : * test test <#{@change.requester.email}> -*\r\n> *Note content:*\r\n> sample note\r\n> line of the email.\r\n>[#CHN-#{@change.display_id}]:#{@account.id}:fs\r\n>\r\n\r\n",
                                             html: "<div dir=\"ltr\">Sample note</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{@change.display_id}:#{@account_id}:fs</span>\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#CHN-#{@change.display_id}]:#{@account.id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                             attachments: 0,
                                             headers: '',
                                             message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(@change.notes.any?).to be(true)
      expect(@change.notes.first.private).to be(false)
    end

    it 'should create a public note when agent replied via email and requester of change is part of a cc recipient for existing change ' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
      subject = "xxxxxx"
      @change.notes.destroy
      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}", @change.requester.email]}.to_json,
                                             from: "#{@agent.email}",
                                             to: "#{@account.primary_email_config.to_email}",
                                             cc: "#{@change.requester.email}",
                                             subject: subject,
                                             text: "Sample note\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> Added a note . Take a look.\r\n> *Change URL : *https://#{@account.full_domain}/itil/changes/#{@change.display_id} *Subject : * #{@change.subject} *Requester : * test test <#{@change.requester.email}> -*\r\n> *Note content:*\r\n> sample note\r\n> line of the email.\r\n>[#CHN-#{@change.display_id}]:#{@account.id}:fs\r\n>\r\n\r\n",
                                             html: "<div dir=\"ltr\">Sample note</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{@change.display_id}:#{@account_id}:fs</span>\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#CHN-#{@change.display_id}]:#{@account.id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                             attachments: 0,
                                             headers: '',
                                             message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(@change.notes.any?).to be(true)
      expect(@change.notes.first.private).to be(false)
    end

    it 'should create a public note when requester of change replied via email for existing change ' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
      subject = "xxxxxx"
      @change.notes.destroy
      post :create, format: :json, params: { envelope: {"from":"#{@change.requester.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                             from: "#{@change.requester.email}",
                                             to: "#{@account.primary_email_config.to_email}",
                                             subject: subject,
                                             text: "Sample note\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@change.requester.name},\r\n>\r\n> Added a note . Take a look.\r\n> *Change URL : *https://#{@account.full_domain}/itil/changes/#{@change.display_id} *Subject : * #{@change.subject} *Requester : * test test <#{@change.requester.email}> -*\r\n> *Note content:*\r\n> sample note\r\n> line of the email.\r\n>[#CHN-#{@change.display_id}]:#{@account.id}:fs\r\n>\r\n\r\n",
                                             html: "<div dir=\"ltr\">Sample note</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@change.requester.name}</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{@change.display_id}:#{@account_id}:fs</span>\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#CHN-#{@change.display_id}]:#{@account.id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                             attachments: 0,
                                             headers: '',
                                             message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(@change.notes.any?).to be(true)
      expect(@change.notes.first.private).to be(false)
    end

    it 'should create a private note when other user is part of recipient in existing change ' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
      subject = "xxxxxx"
      @change.notes.destroy
      @requester = add_new_user(@account)
      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                             from: "#{@agent.email}",
                                             to: "#{@account.primary_email_config.to_email}, #{@requester.email}",
                                             subject: subject,
                                             text: "Sample note\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> Added a note . Take a look.\r\n> *Change URL : *https://#{@account.full_domain}/itil/changes/#{@change.display_id} *Subject : * #{@change.subject} *Requester : * test test <#{@change.requester.email}> -*\r\n> *Note content:*\r\n> sample note\r\n> line of the email.\r\n>[#CHN-#{@change.display_id}]:#{@account.id}:fs\r\n>\r\n\r\n",
                                             html: "<div dir=\"ltr\">Sample note</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{@change.display_id}:#{@account_id}:fs</span>\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#CHN-#{@change.display_id}]:#{@account.id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                             attachments: 0,
                                             headers: '',
                                             references: "<xxxxxxxxxxx.workers-xxxxxx@private_note.xxxxx.com>",
                                             message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(@change.notes.any?).to be(true)
      expect(@change.notes.first.private).to be(true)
    end

    it 'should create a private note when user is not present in product but part of recipient in existing change ' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
      subject = "xxxxxx"
      @change.notes.destroy
      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                             from: "#{@agent.email}",
                                             to: "#{@account.primary_email_config.to_email}, " + 'testuser@gmail.com',
                                             subject: subject,
                                             text: "Sample note\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> Added a note . Take a look.\r\n> *Change URL : *https://#{@account.full_domain}/itil/changes/#{@change.display_id} *Subject : * #{@change.subject} *Requester : * test test <#{@change.requester.email}> -*\r\n> *Note content:*\r\n> sample note\r\n> line of the email.\r\n>[#CHN-#{@change.display_id}]:#{@account.id}:fs\r\n>\r\n\r\n",
                                             html: "<div dir=\"ltr\">Sample note</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{@change.display_id}:#{@account_id}:fs</span>\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#CHN-#{@change.display_id}]:#{@account.id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                             attachments: 0,
                                             headers: '',
                                             references: "<xxxxxxxxxxx.workers-xxxxxx@private_note.xxxxx.com>",
                                             message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(@change.notes.any?).to be(true)
      expect(@change.notes.first.private).to be(true)
    end

    it 'Should create a public note when replied via email for existing change with request for change feature false' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(false)
      subject = "xxxxxx"
      @change.notes.destroy
      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Sample note\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> Added a note . Take a look.\r\n> *Change URL : *https://#{@account.full_domain}/itil/changes/#{@change.display_id} *Subject : * #{@change.subject} *Requester : * test test <#{@change.requester.email}> -*\r\n> *Note content:*\r\n> sample note\r\n> line of the email.\r\n>[#CHN-#{@change.display_id}]:#{@account.id}:fs\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Sample note</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{@change.display_id}:#{@account_id}:fs</span>\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#CHN-#{@change.display_id}]:#{@account.id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(@change.notes.any?).to be(true)
    end

    it 'should approve the approval when email contains Email approval keyword - Approved at first line' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    end

    it 'should approve the approval when email id is in camecase format' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      member = add_new_user(@account, { email: 'CamelCaseEmail@gmail.com'})
      approval = create_approval({approvable: @change, member_id: member.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{member.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{member.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{member.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div><div dir=\"ltr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{member.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    end

    it 'should reject the approval when email contains Email approval keyword - Rejected at first line' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Rejected\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Rejected<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
    end

    it 'should appove/reject the approval when reply email comes from email domain is yahoo' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      member = add_new_user(@account, { email: 'approver@yahoo.com'})
      approval = create_approval({approvable: @change, member_id: member.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, params: { envelope: {"from":"#{member.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{member.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "ApproveRemark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{member.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div class=\"ydp3634939yahoo-style-wrap\" style=\"font-family:Helvetica Neue, Helvetica, Arial, sans-serif;font-size:16px;\"><div></div>\r\n<div dir=\"ltr\">approve</div><div dir=\"ltr\">remarks</div><div><br /></div>\r\n</div><div id=\"yahoo_quoted_4921733639\" class=\"yahoo_quoted\">\r\nOn Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><div><div id=\"yiv8339754418\">\t<div style=\"font-family:-apple-system, BlinkMacSystemFont, Segoe UI, Roboto, Helvetica Neue, Arial, sans-serif;font-size:14px;\">\r\n\t\t<p>Hi #{member.name}, <br /><br />A new Service Request has been submitted for your approval.<br /><br />\r\n<div class=\"yiv8339754418watcher_highlight\">You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;min-height:0px;max-height:0px;line-height:0px;color:#ffffff;\">[#SR-248]:7101309:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;min-height:0px;max-height:0px;line-height:0px;color:#ffffff;\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</div></div>\r\n</div>\r\n</div>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}, format: :json
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    end

    it 'should not approve the approval when reply email comes from yahoo email client without approval content' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      member = add_new_user(@account, { email: 'approver@yahoo.com'})
      approval = create_approval({approvable: @change, member_id: member.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, params: { envelope: {"from":"#{member.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{member.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "ApproveRemark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{member.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div class=\"ydp3634939yahoo-style-wrap\" style=\"font-family:Helvetica Neue, Helvetica, Arial, sans-serif;font-size:16px;\"><div></div>\r\n<div dir=\"ltrs\">approve</div><div dir=\"ltrs\">remarks</div><div><br /></div>\r\n</div><div id=\"yahoo_quoted_4921733639\" class=\"yahoo_quoted\">\r\nOn Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><div><div id=\"yiv8339754418\">\t<div style=\"font-family:-apple-system, BlinkMacSystemFont, Segoe UI, Roboto, Helvetica Neue, Arial, sans-serif;font-size:14px;\">\r\n\t\t<p>Hi #{member.name}, <br /><br />A new Service Request has been submitted for your approval.<br /><br />\r\n<div class=\"yiv8339754418watcher_highlight\">You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;min-height:0px;max-height:0px;line-height:0px;color:#ffffff;\">[#SR-248]:7101309:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;min-height:0px;max-height:0px;line-height:0px;color:#ffffff;\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</div></div>\r\n</div>\r\n</div>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}, format: :json
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end

    it 'should appove/reject the approval when reply email comes from yahoo client with domain myyahoo' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      member = add_new_user(@account, { email: 'approver@myyahoo.com'})
      approval = create_approval({approvable: @change, member_id: member.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, params: { envelope: {"from":"#{member.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{member.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "ApproveRemark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{member.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div class=\"ydp3634939yahoo-style-wrap\" style=\"font-family:Helvetica Neue, Helvetica, Arial, sans-serif;font-size:16px;\"><div></div>\r\n<div dir=\"ltr\">approve</div><div dir=\"ltr\">remarks</div><div><br /></div>\r\n</div><div id=\"yahoo_quoted_4921733639\" class=\"yahoo_quoted\">\r\nOn Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><div><div id=\"yiv8339754418\">\t<div style=\"font-family:-apple-system, BlinkMacSystemFont, Segoe UI, Roboto, Helvetica Neue, Arial, sans-serif;font-size:14px;\">\r\n\t\t<p>Hi #{member.name}, <br /><br />A new Service Request has been submitted for your approval.<br /><br />\r\n<div class=\"yiv8339754418watcher_highlight\">You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;min-height:0px;max-height:0px;line-height:0px;color:#ffffff;\">[#SR-248]:7101309:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;min-height:0px;max-height:0px;line-height:0px;color:#ffffff;\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</div></div>\r\n</div>\r\n</div>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}, format: :json
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    end

    it 'should appove/reject the approval when reply email comes from email client yahoo with yahoostyle class' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      member = add_new_user(@account, { email: 'approver@ymail.com'})
      approval = create_approval({approvable: @change, member_id: member.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, params: { envelope: {"from":"#{member.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{member.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "ApproveRemarks in second line!\r\n    On Thursday, 17 November, 2022, 09:36:30 am IST, sasus <#{@account.primary_email_config.to_email}> wrote:  \r\n \r\n   \r\nHallo #{member.name},\r\n\r\n\r\n\r\nYou can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail - 'Approved, Approve, Rejected, Reject.'\r\nWhile replying to the email, please add additional remarks in the second line of the email(Remarks are mandatory while rejecting the request).\r\n",
                      html: "<html><head></head><body><div class=\"ydp4799d4b8yahoo-style-wrap\" style=\"font-family:Helvetica Neue, Helvetica, Arial, sans-serif;font-size:16px;\"><div></div>\r\n        <div dir=\"ltr\" data-setdir=\"false\">Approve</div><div dir=\"ltr\" data-setdir=\"false\">Remarks in second line!</div><div><br></div>\r\n        \r\n        </div><div id=\"yahoo_quoted_8778921458\" class=\"yahoo_quoted\">\r\n            <div style=\"font-family:'Helvetica Neue', Helvetica, Arial, sans-serif;font-size:13px;color:#26282a;\">\r\n                \r\n                <div>\r\n                    On Thursday, 17 November, 2022, 09:36:30 am IST, sasus &lt;#{@account.primary_email_config.to_email}&gt; wrote:\r\n                </div>\r\n                <div><br></div>\r\n                <div><br></div>\r\n                <div><div id=\"yiv7421907489\">\t<div style=\"font-family:-apple-system, BlinkMacSystemFont, Segoe UI, Roboto, Helvetica Neue, Arial, sans-serif;font-size:14px;\">\r\n\t\t<p>Hallo #{member.name},</p><p><br></p><div class=\"yiv7421907489watcher_highlight\">You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<span><strong> 'Approved, Approve, Rejected, Reject.'</strong></span><br>While replying to the email, please add additional remarks in the second line of the email(Remarks are mandatory while rejecting the request).</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;min-height:0px;max-height:0px;line-height:0px;color:#ffffff;\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;min-height:0px;max-height:0px;line-height:0px;color:#ffffff;\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</div></div>\r\n            </div>\r\n        </div></body></html>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}, format: :json
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    end

    it 'should approve the approval when delegatee replies to the email with the keywords' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      delegatee = add_test_agent(@account)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], delegatee_id: delegatee.id})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{delegatee.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{delegatee.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> This approval request is delegated to you by #{@agent.name}. A new change has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br /> This approval request is delegated to you by #{@agent.name}. A new change\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      format: :json,
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    end

    it 'should not approve/reject the approval based on Email reply when email does not have keywords' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approval from email\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end

    it 'should not approve/reject the approval based on Email reply when the email approval checbox is not selected in email notification' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(false)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end

    it 'should not approve/reject the approval when email does not contains hidden approval identifier' do
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new change has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new change\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end

    it 'should not approve/reject the approval when third person replies with the keywords' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      member = add_test_agent(@account)
      unaccessible_user = add_test_agent(@account)
      approval = FactoryBot.create(:itil_approvals, {approvable: @change, member_id: member.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: @change.class.name, token: Faker::Lorem.sentence, deleted: false})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, format: :json, params: { envelope: {"from": "#{unaccessible_user.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{unaccessible_user.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line, Approval from third person\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{member.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{member.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end

    it 'should not approve/reject the approval when its already cancelled' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, format: :json, params: { envelope: {"from": "#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new change has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new change\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
      expect(response.status).to eq(200)
    end

    it 'should not approve/reject the approval when approval identifier doesnt contains current account id' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, format: :json, params: { envelope: {"from": "#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new change has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new change\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id + 1}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      expect(response.status).to eq(200)
    end

    it 'should throw exception when remark regex doesnt match' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"
      post :create, format: :json, params: { envelope: {"from": "#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\n <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new change has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">500 &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new change\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
    end

    it 'should add whole body content to remark till quoted text when remark regex doesnt match' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      member = add_test_agent(@account)
      approval = FactoryBot.create(:itil_approvals, {approvable: @change, member_id: member.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: @change.class.name, token: Faker::Lorem.sentence, deleted: false})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{member.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{member.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Approve\r\n Remark in the second line\r\n\r\n------original message---- <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{member.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Approve<div>Remark in the second line</div></div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{member.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    end

    it 'should not reject the approval when email body does not contanns remark' do
      allow_any_instance_of(Account).to receive(:email_approval_enabled?).and_return(true)
      approval = create_approval({approvable: @change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      encoded_display_id = "[#{approval.account.ticket_id_delimiter}#{approval.approvable.human_display_id}]"
      subject = "Request for approval - #{encoded_display_id}"

      post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                      from: "#{@agent.email}",
                      to: "#{@account.primary_email_config.to_email}",
                      subject: subject,
                      text: "Rejected\r\nOn Wed, Sep 14, 2022 at 11:27 AM <#{@account.primary_email_config.to_email}>\r\nwrote:\r\n\r\n> Hi #{@agent.name},\r\n>\r\n> A new service request has been submitted for your approval.\r\n> You can also approve/reject the request by replying to this email with\r\n> only one of the following words as the first line of the mail -*\r\n> 'Approved, Approve, Rejected, Reject.'*\r\n> While replying to the email, please add additional remarks in the second\r\n> line of the email.\r\n>\r\n>\r\n\r\n",
                      html: "<div dir=\"ltr\">Rejected</div><br /><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Wed, Sep 14, 2022 at 11:27 AM  &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" rel=\"noreferrer\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br /></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:&#34;arial black&#34;,sans-serif;font-size:14px\">\r\n\t\t<p>Hi #{@agent.name}, <br /><br />A new service request\r\n  has been submitted for your approval.<div>You can also approve/reject the request by replying to this email with only one of the following words as the first line of the mail -<strong> &#39;Approved, Approve, Rejected, Reject.&#39;</strong><br />While replying to the email, please add additional remarks in the second line of the email.</div>\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{encoded_display_id}:#{approval.account_id}:fs</span>\r\n<span title=\"fd_aprvl_identifier\" style=\"font-size:0px;font-family:fdaprvlid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">#{approval.id}:#{approval.account_id}:fs</span>\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br />\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                      attachments: 0,
                      headers: '',
                      message_id: '<abcd>'}
      expect(response.status).to eq(200)
      expect(approval.reload.approval_status).to be Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end
  end

  describe 'Email processing for multi-workspace collaboration' do
    describe 'Incoming email processing' do
      before do
        allow(Account).to receive(:current).and_return(Account.current)
        allow(Account.current).to receive(:esm_ws_email_collab_v1?).and_return(true)
        @primary_ws = Workspace.primary_workspace
        @secondary_ws = create_workspaces(
          name: 'hr',
          state: Workspace::WORKSPACE_STATE[:active],
          primary: false
        )
        @it_workspace = create_workspaces(
          name: 'it equivalent',
          state: Workspace::WORKSPACE_STATE[:active],
          primary: false,
          template_type: :it
        )
        primary_name = Faker::Name.first_name
        secondary_name = Faker::Name.first_name
        domain = Faker::Internet.domain_word
        primary_email = "#{primary_name}@#{domain}.com"
        secondary_email = "#{secondary_name}@#{domain}.com"
        @primary_email_config = FactoryBot.build(:email_config, to_email: "#{domain}com#{primary_name}@#{@account.full_domain}", reply_email: primary_email, account_id: @account.id, active: true, workspace_id: @primary_ws.display_id)
        @secondary_email_config = FactoryBot.build(:email_config, to_email: "#{domain}com#{secondary_name}@#{@account.full_domain}", reply_email: secondary_email, account_id: @account.id, active: true, workspace_id: @secondary_ws.display_id)
        EmailConfig.upsert(@primary_email_config.attributes)
        EmailConfig.upsert(@secondary_email_config.attributes)
        @primary_email_config = EmailConfig.find_by(reply_email: primary_email)
        @secondary_email_config = EmailConfig.find_by(reply_email: secondary_email)
      end

      it 'creates a new ticket based on subject if support address differs from ticket workspace' do
        ticket = create_ticket(workspace_id: @secondary_ws.display_id)
        ticket_count_before = @account.tickets.count
        post :create, format: :json, params: {
          envelope: {
            from: @agent.email,
            to: [@account.primary_email_config.to_email]
          }.to_json,
          from: @agent.email,
          to:  @account.primary_email_config.to_email,
          subject: "Re:#{ticket.subject} [#{@account.ticket_id_delimiter}#{ticket.human_display_id}]",
          text: 'Replying back to MI email',
          html: 'Replying back to MI email',
          attachments: 0,
          headers: ''
        }
        expect(response).to have_http_status(:ok)
        expect(@account.tickets.count).to eq(ticket_count_before + 1)
      end

      it 'adds notes to existing tickets when replies come to the same recipient' do
        subject = "Test node addition in existing tickets from different workspaces"
        email_configs = [@primary_email_config, @secondary_email_config]
        email_configs.each do |email_config|
          post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{email_config.to_email}"]}.to_json,
                                                 from: "#{@agent.email}",
                                                 to: "#{email_config.to_email}",
                                                 subject: "#{subject}_#{email_config.workspace.id}" ,
                                                 text: 'test',
                                                 html: 'test<br/>',
                                                 attachments: 0,
                                                 headers: '',
                                                 message_id: '<abcdd>'}
        end
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               subject: 'Test private note add in exisitng ticket',
                                               text: 'test',
                                               html: 'test<br/>',
                                               attachments: 0,
                                               headers: '',
                                               references: "<abcdd><abcd@private_note.#{AppConfig['base_domain'][Rails.env]}>"}
        tickets = @account.reload.tickets.last(2)
        expect(tickets.pluck(:subject)).to match_array(["#{subject}_#{@secondary_email_config.workspace.id}", "#{subject}_#{@primary_email_config.workspace.id}"])
        expect(@account.notes.where(notable: tickets.first).count).to eq(1)
      end

      # it 'creates a new ticket when the existing ticket created in the support addresses workspace is deleted' do
      #   subject = "create ticket"
      #   post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
      #                                          from: "#{@agent.email}",
      #                                          to: "#{@account.primary_email_config.to_email}",
      #                                          subject: "#{subject}_#{@account.primary_email_config.workspace.id}" ,
      #                                          text: 'test',
      #                                          html: 'test<br/>',
      #                                          attachments: 0,
      #                                          headers: '',
      #                                          message_id: '<abcdd>'}
      #   ticket_count_before = @account.tickets.count
      #   ticket = @account.reload.tickets.last
      #   ticket.update!(deleted: true)
      #   post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
      #                                          from: "#{@agent.email}",
      #                                          to: "#{@account.primary_email_config.to_email}",
      #                                          subject: 'Test private note add in exisitng ticket',
      #                                          text: 'test',
      #                                          html: 'test<br/>',
      #                                          attachments: 0,
      #                                          headers: '',
      #                                          references: "<abcdd><abcd@private_note.#{AppConfig['base_domain'][Rails.env]}>"}
      #   expect(@account.tickets.count).to eq(ticket_count_before + 1)
      # end

      context 'when existing ticket is deleted' do
        let(:subject_line) { "create ticket" }
        let(:workspace_id) { @account.primary_email_config.workspace.id }
        let(:from_email)   { @agent.email }
        let(:to_email)     { @account.primary_email_config.to_email }
        let(:message_id)   { '<abcdd>' }
        before do
          post :create, format: :json, params: {
            envelope: { from: from_email, to: [to_email] }.to_json,
            from: from_email,
            to: to_email,
            subject: "#{subject_line}_#{workspace_id}",
            text: 'test',
            html: 'test<br/>',
            attachments: 0,
            headers: '',
            message_id: message_id
          }
          @ticket_count_before = @account.tickets.count
          @original_ticket = @account.reload.tickets.last
          @original_ticket.update!(deleted: true)
        end
        it 'creates a new ticket when the existing ticket created in the support addresses workspace is deleted' do
          post :create, format: :json, params: {
            envelope: { from: from_email, to: [to_email] }.to_json,
            from: from_email,
            to: to_email,
            subject: 'Test private note add in existing ticket',
            text: 'test',
            html: 'test<br/>',
            attachments: 0,
            headers: '',
            references: "#{message_id}<abcd@private_note.#{AppConfig['base_domain'][Rails.env]}>"
          }
          expect(@account.tickets.count).to eq(@ticket_count_before + 1)
        end
        context "and the deleted ticket is unarchived later" do
          it "appends emails to both the new and unarchived tickets" do
            post :create, format: :json, params: {
              envelope: { from: from_email, to: [to_email] }.to_json,
              from: from_email,
              to: to_email,
              subject: 'Test private note add in existing ticket',
              text: 'test',
              html: 'test<br/>',
              attachments: 0,
              headers: '',
              references: "#{message_id}<abcd@private_note.#{AppConfig['base_domain'][Rails.env]}>"
            }
            expect(@account.tickets.count).to eq(@ticket_count_before + 1)
            ticket_count = @account.tickets.count
            note_count1 = @account.tickets.last.notes.count
            note_count2 = @account.tickets[-2].notes.count
            @original_ticket.update!(deleted: false)
            post :create, format: :json, params: {
              envelope: { from: from_email, to: [to_email] }.to_json,
              from: from_email,
              to: to_email,
              subject: 'Another reply to both tickets',
              text: 'test reply',
              html: 'test reply<br/>',
              attachments: 0,
              headers: '',
              references: "#{message_id}<abcd@private_note.#{AppConfig['base_domain'][Rails.env]}>"
            }
            expect(@account.tickets.count).to eq(ticket_count)
            expect(@account.tickets.last.notes.count).to eq(note_count1 + 1)
            expect(@account.tickets[-2].notes.count).to eq(note_count2 + 1)
          end
        end
      end

      it 'creates a new ticket when a reply is sent to a different email address' do
        original_email = @primary_email_config.to_email
        new_email = @secondary_email_config.to_email
        post :create, format: :json, params: {
          envelope: { from: @agent.email, to: [original_email] }.to_json,
          from: @agent.email,
          to: original_email,
          subject: 'Initial ticket',
          text: 'Initial message',
          html: 'Initial message',
          attachments: 0,
          headers: '',
          message_id: '<msg1>'
        }

        ticket_count_before = @account.tickets.count
        post :create, format: :json, params: {
          envelope: { from: @agent.email, to: [new_email] }.to_json,
          from: @agent.email,
          to: new_email,
          cc: new_email,
          subject: 'Reply to different address',
          text: 'Reply message',
          html: 'Reply message',
          attachments: 0,
          headers: '',
          message_id: '<msg2>'
        }
        expect(@account.tickets.count).to eq(ticket_count_before + 1)
      end

      it 'creates a new ticket when a forward is sent to a different email address' do
        sec_ws = create_workspaces(
          name: Faker::Name.first_name,
          state: Workspace::WORKSPACE_STATE[:active],
          primary: false,
        )
        secondary_name = Faker::Name.first_name
        domain = Faker::Internet.domain_word
        secondary_email = "#{secondary_name}@#{domain}.com"
        EmailConfig.upsert({to_email: "#{domain}com#{secondary_name}@#{@account.full_domain}", reply_email: secondary_email, account_id: @account.id, active: true, workspace_id: sec_ws.display_id})
        secondary_email_config = EmailConfig.find_by(to_email: "#{domain}com#{secondary_name}@#{@account.full_domain}")
        original_email = @primary_email_config.reply_email
        new_email = secondary_email_config.to_email
        post :create, format: :json, params: {
          envelope: { from: @agent.email, to: [original_email] }.to_json,
          from: @agent.email,
          to: original_email,
          subject: 'Before forward ticket',
          text: 'Before forward message',
          html: 'Before forward message',
          attachments: 0,
          headers: '',
          message_id: '<msg1>'
        }

        ticket_count_before = @account.tickets.count
        post :create, format: :json, params: {
          envelope: { from: @agent.email, to: [new_email] }.to_json,
          from: @agent.email,
          to: new_email,
          cc: new_email,
          subject: 'Forward to different address',
          text: "IT DROPBOX2 GMAIL FORWADED\r\n---------- Forwarded message ---------\r\nFrom: dropbox-migration <#{original_email}>\r\nDate: Tue, Nov 11, 2025 at 12:33 PM\r\n",
          html: 'Forward message',
          attachments: 0,
          headers: '',
          message_id: '<msg2>'
        }
        expect(@account.tickets.count).to eq(ticket_count_before + 1)
        expect(account.tickets.find_by(subject: 'Forward to different address')).to be_present
      end

      it 'adds email to existing ticket using hidden identifier when redis mapping is missing for ticket workspace' do
        @primary_ws.make_current
        ticket = create_ticket
        ticket_note_count = ticket.notes.count
        key = "EMAIL_TICKET_ID_V2:#{@account.id}:message-id-1@example.com"
        redis_hash = {
          key => { @secondary_ws.display_id.to_s => "#{ticket.display_id}:abcd" }
        }
        allow($redis_others).to receive(:hgetall) do |key|
          redis_hash[key] || {}
        end
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               references: "<message-id-1@example.com>",
                                               subject: ticket.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktwsid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket.human_display_id}]:#{@account.id}:#{ticket.workspace_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(ticket_note_count + 1).to eq(ticket.notes.count)
      end

      it 'adds email to ticket using hidden identifier when redis has invalid ticket Id' do
        @primary_ws.make_current
        ticket = create_ticket
        ticket_note_count = ticket.notes.count
        dummy_ticket_id = ticket.display_id.to_i + 1
        key = "EMAIL_TICKET_ID_V2:#{@account.id}:message-id-1@example.com"
        redis_hash = {
          key => { @primary_ws.display_id.to_s => "#{dummy_ticket_id}:abcd" }
        }
        allow($redis_others).to receive(:hgetall) do |key|
          redis_hash[key] || {}
        end
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               references: "<message-id-1@example.com>",
                                               subject: ticket.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktwsid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket.human_display_id}]:#{@account.id}:#{ticket.workspace_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(ticket_note_count + 1).to eq(ticket.notes.count)
      end

      it 'adds email to existing ticket in the appropriate workspace based on hidden identifier span title for msp accounts' do
        allow(ApplicationHelper).to receive(:msp_enabled?).and_return(true)
        allow(Account.current).to receive(:esm_ws_email_collab_v1?).and_return(false)
        @primary_ws.make_current
        ticket = create_ticket
        ticket_note_count = ticket.notes.count
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               references: "<message-id-1@example.com>",
                                               subject: "dummy",
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket.human_display_id}]:#{@account.id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(ticket_note_count + 1).to eq(ticket.notes.count)
      end

      it 'adds email to correct workspace ticket using hidden identifier' do
        @primary_ws.make_current
        ticket1 = create_ticket
        ticket1_note_count = ticket1.notes.count
        ticket2 = create_ticket(workspace_id: @secondary_ws.display_id)
        ticket2_note_count = ticket1.notes.count
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               references: "<message-id-1@example.com>",
                                               subject: ticket1.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.human_display_id}]:#{@account.id}:#{@primary_ws.display_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b><span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket2.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket2.human_display_id}]:#{@account.id}:#{@secondary_ws.display_id}:fs</span>",
                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(ticket1_note_count + 1).to eq(ticket1.notes.count)
        expect(ticket2_note_count).to eq(ticket2.notes.count) # doesn't belong to primary_email_config's workspace id
      end

      it 'adds email to correct ticket in workspace using hidden identifier after ticket is moved' do
        @primary_ws.make_current
        ticket1 = create_ticket
        ticket1_note_count = ticket1.notes.count
        ticket2 = create_ticket(workspace_id: @secondary_ws.display_id)
        ticket2_note_count = ticket2.notes.count
        ticket2.workspace_id = @primary_ws.display_id
        ticket2.run_callbacks(:commit) do
          ticket2.save!
        end
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               references: "<message-id-1@example.com>",
                                               subject: ticket1.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.human_display_id}]:#{@account.id}:#{@primary_ws.display_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b><span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket2.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket2.human_display_id}]:#{@account.id}:#{@secondary_ws.display_id}:fs</span>",
                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(ticket1_note_count + 1).to eq(ticket1.notes.count)
        expect(ticket2_note_count + 1).to eq(ticket2.notes.count)
      end

      it 'does not add identify ticket in the content if account is incorrect and creates a ticket' do
        @primary_ws.make_current
        ticket1 = create_ticket
        ticket1_note_count = ticket1.notes.count
        dummy_ticket_id = ticket1.display_id.to_i + 1
        dummy_account_id = @account.id.to_i + 1
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               references: "<message-id-1@example.com>",
                                               subject: ticket1.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{dummy_ticket_id}]:#{dummy_account_id}:#{@primary_ws.display_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b><span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{dummy_ticket_id}]:#{dummy_account_id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{dummy_ticket_id}]:#{dummy_account_id}:#{@secondary_ws.display_id}:fs</span>",
                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(ticket1_note_count).to eq(ticket1.notes.count)
      end

      it 'should create ticket if the requester is not part of the identified ticket through content' do
        @primary_ws.make_current
        sample_ticket = create_ticket
        ticket_note_count = sample_ticket.notes.count
        ticket_count_before = @account.tickets.count
        @req = add_new_user(@account)
        post :create, format: :json, params: {
          envelope: {"from":"#{@req.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
          from: "#{@req.email}",
          to: "#{@account.primary_email_config.to_email}",
          references: "<message-id-1@example.com>",
          subject: sample_ticket.subject,
          text: "Replying back to email",
          html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{sample_ticket.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{sample_ticket.human_display_id}]:#{@account.id}:#{@primary_ws.display_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
          attachments: 0,
          headers: ''
        }
        expect(response.status).to eq(200)
        expect(ticket_note_count).to eq(sample_ticket.notes.count)
        expect(@account.tickets.count).to eq(ticket_count_before + 1)
      end

      it 'should add note in ticket if the requester is part of the identified ticket through content' do
        @primary_ws.make_current
        @req = add_new_user(@account)
        sample_ticket = create_ticket({cc_emails: [@req.email]})
        ticket_note_count = sample_ticket.notes.count
        ticket_count_before = @account.tickets.count
        post :create, format: :json, params: {
          envelope: {"from":"#{@req.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
          from: "#{@req.email}",
          to: "#{@account.primary_email_config.to_email}",
          references: "<message-id-1@example.com>",
          subject: sample_ticket.subject,
          text: "Replying back to email",
          html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{sample_ticket.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{sample_ticket.human_display_id}]:#{@account.id}:#{@primary_ws.display_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
          attachments: 0,
          headers: ''
        }
        expect(response.status).to eq(200)
        expect(sample_ticket.notes.count).to eq(ticket_note_count + 1)
        expect(@account.tickets.count).to eq(ticket_count_before)
      end

      it 'does not add identify ticket in the content if ticket is incorrect and creates a ticket' do
        @primary_ws.make_current
        ticket1 = create_ticket
        dummy_ticket_id = "dummy"
        ticket_count_before = @account.tickets.count
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               references: "<message-id-1@example.com>",
                                               subject: ticket1.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{dummy_ticket_id}]:#{@account.id}:#{@primary_ws.display_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b><span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{dummy_ticket_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{dummy_ticket_id}]:#{@account.id}:#{@secondary_ws.display_id}:fs</span>",
                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(@account.tickets.count).to eq(ticket_count_before + 1)
      end

      it 'does not add identify ticket in the content if ticket is deleted and creates a ticket' do
        @primary_ws.make_current
        ticket1 = create_ticket
        ticket1.update!(deleted: true)
        ticket_count_before = @account.tickets.count
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               references: "<message-id-1@example.com>",
                                               subject: ticket1.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.human_display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.display_id}]:#{@account.id}:#{@primary_ws.display_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b><span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.display_id}]:#{@account.id}:fs</span><span title=\"fd_tkt_ws_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{ticket1.display_id}]:#{@account.id}:#{@secondary_ws.display_id}:fs</span>",
                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(@account.tickets.count).to eq(ticket_count_before + 1)
      end

      it 'adds to existing PCR in the appropriate workspace based on hidden identifier span title' do
        @primary_ws.make_current
        problem = create_problem
        problem_note_count = problem.notes.count
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               subject: problem.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\t\r\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktwsid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{problem.human_display_id}]:#{@account.id}:#{problem.workspace_id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(problem_note_count).to eq(problem.notes.count)
      end

      it 'does not add it to the existing PCR as it belongs to a different workspace based on the hidden identifier span title' do
        @primary_ws.make_current
        problem1 = create_problem
        problem_note_count = problem1.notes.count
        @primary_ws.make_current
        problem2 = create_problem
        post :create, format: :json, params: { envelope: {"from":"#{@agent.email}", "to":["#{@account.primary_email_config.to_email}"]}.to_json,
                                               from: "#{@agent.email}",
                                               to: "#{@account.primary_email_config.to_email}",
                                               subject: problem1.subject,
                                               text: "Replying back to email",
                                               html: "<div dir=\"ltr\">Replying back to email.</div><br><div class=\"gmail_quote\"><div dir=\"ltr\" class=\"gmail_attr\">On Mon, Jun 26, 2023 at 1:04 PM &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\">#{@account.primary_email_config.to_email}</a>&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0px 0px 0px 0.8ex;border-left:1px solid rgb(204,204,204);padding-left:1ex\">\t<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n\t\t\r\n<div style=\"font-family:verdana,arial,sans-serif;font-size:14px\">\r\n<div>Hi,<br><br>\r\n</div>\r\n<div>Plz have a look.</div>\r\n<div><br></div>\r\n<div>Thanks</div>\r\n<div></div>\r\n<div><br></div>\r\n<div><br></div>\r\n</div>\r\n<div>\r\n        <blockquote>On Mon, 26 Jun 13:03\r\n          <span>, &lt;<a href=\"mailto:#{@account.primary_email_config.to_email}\" target=\"_blank\">#{@account.primary_email_config.to_email}</a>&gt;  wrote:\r\n          <div style=\"font-family:verdana,arial,sans-serif;font-size:14px\"><div>Sample</div></div>\r\n        </span>\r\n</blockquote>\r\n       </div> <div><br></div>\r\n\r\n\r\n\r\n<span title=\"fd_tkt_identifier\" style=\"font-size:0px;font-family:fdtktid;min-height:0px;height:0px;opacity:0;max-height:0px;line-height:0px;color:rgb(255,255,255)\">[#{account.ticket_id_delimiter}#{problem2.human_display_id}]:#{@account.id}:fs</span>\r\n\r\n\r\n\t</div>\r\n</blockquote></div>\r\n\r\n<br>\r\n<b style=\"color:rgb(34,34,34);font-family:Calibri,sans-serif;font-size:14.6667px;background-color:rgb(255,255,255)\"><i><span style=\"font-size:6.5pt;font-family:Arial,sans-serif;color:rgb(153,153,153);letter-spacing:0.1pt;background-image:initial;background-position:initial;background-repeat:initial\"></span></i></b>",                                               attachments: 0,
                                               headers: '' }
        expect(response.status).to eq(200)
        expect(problem_note_count).to eq(problem1.notes.count)
      end
    end
  end
end
