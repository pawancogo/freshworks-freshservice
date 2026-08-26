require 'spec_helper'

describe Admin::EmailConfigsController do
  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  it 'should validate the custom mailbox settings' do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    allow(controller).to receive(:verify_using_service).and_return({
      'RequestId': SecureRandom.hex(24),
      'custom_mailbox_incoming' => {
        'Status' => 'Failure'
      },
      'custom_mailbox_outgoing' => {
          'Status' => 'Failure'
      }
    })
    post :validate_mailbox_details, params: { email_config: { name: Faker::Name.name,
                                      reply_email: mailbox_username,
                                      group_id: '',
                                      to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                      smtp_mailbox_attributes: { _destroy: '0',
                                                                  server_name: 'smtp.gmail.com',
                                                                  port: '587',
                                                                  use_ssl: 'true',
                                                                  authentication: 'plain',
                                                                  user_name: mailbox_username,
                                                                  password: mailbox_password,
                                                                  domain: 'freshpo.com'
                                                                  },
                                      imap_mailbox_attributes: { _destroy: '0',
                                                                  server_name: 'imap.gmail.com',
                                                                  port: '993',
                                                                  use_ssl: 'true',
                                                                  delete_from_server: '0',
                                                                  authentication: 'plain',
                                                                  user_name: mailbox_username,
                                                                  password: mailbox_password,
                                                                  folder: 'inbox'
                                                                }
                                      }
                                    }
    result = JSON.parse(response.body)
    result['success'].should be false
    result['msg'].should_not be_eql('')
  end

end
