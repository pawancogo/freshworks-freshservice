# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::Integrations::DocusignHandler do
  include Cmdb::CmdbTestHelper
  include Cmdb::VendorHelper

  before do
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    @app_name = 'docusign'
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    @installed_application = install_docusign
    user_config = {account: 'dev-freshservicedev', service_key: 'c42e91daad204608c041fabc8c6cf68b', service_name: 'ghost'}
    @user_creds = Integrations::UserCredential.add_or_update(@installed_application, Account.current.agents.first, user_config)
    @app_config = { account: 'dev-freshservicedev'}
    vendor = create_itil_vendor
    @new_contract = create_contract({vendor_id: vendor.id, include_attachments: true, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"}})
    @new_contract.reload
    @integrated_resource = FactoryBot.build(:integrated_resource, installed_application_id: @installed_application.id,
     account_id: @account.id, local_integratable_id: @new_contract.current_data.id, local_integratable_type: "Cmdb::ContractRenewal",
     config_data: { recipients: [{ email: "sampler@mail.com" }], attachments: [] }
    )
    @integrated_resource.save!

    @params = {
        "DocuSignEnvelopeInformation" => {
            "EnvelopeStatus" => {
                "RecipientStatuses" => {
                    "RecipientStatus" => {
                        "Type" => "Signer",
                        "Email" => "sampler@mail.com",
                        "UserName" => "SampleUser",
                        "RoutingOrder" => "1",
                        "Sent" => "2024-05-15T22:46:25.303",
                        "Delivered" => "2024-05-15T22:48:47.097",
                        "Signed" => "2024-05-15T22:48:54.937",
                        "DeclineReason" => {
                            "xsi:nil" => "true"
                        },
                        "Status" => "Completed",
                        "RecipientIPAddress" => "182.73.13.166",
                        "CustomFields" => nil,
                        "TabStatuses" => {
                            "TabStatus" => {
                                "TabType" => "SignHere",
                                "Status" => "Signed",
                                "XPosition" => "229",
                                "YPosition" => "1123",
                                "TabLabel" => "Signature 92d78a8c-79ec-4f9e-9682-ee06721f068f",
                                "TabName" => "SignHere",
                                "TabValue" => nil,
                                "DocumentID" => "1",
                                "PageNumber" => "1"
                            }
                        },
                        "AccountStatus" => "Active",
                        "EsignAgreementInformation" => {
                            "AccountEsignId" => "eb26453c-8e6b-4f28-93c3-ffb17fb5089f",
                            "UserEsignId" => "fc3ab333-c5cd-45d4-9e8c-2b39247c7e08",
                            "AgreementDate" => "2024-05-15T22:48:47.08"
                        },
                        "RecipientId" => "75f62e1f-a6d3-4511-9f8b-0e904e0aa220"
                    }
                },
                "EnvelopeID" => "FD-1",
                Status: "Completed"
            },
            "DocumentPDFs" => {
                "DocumentPDF" => {
                    "Name" => 'PO 008_2022-23.pdf',
                    "PDFBytes" => "JVBERi0xLjUKJfv8/f4KNyAwIG9iago8PC9MZW5ndGggND4+c3RyZWFtCgogcSAKZW5kc3RyZWFtCmVuZG9iago4IDAgb2"
                }
            }
        }
    }
  end

  it 'docusign status completed case' do
    Sidekiq::Testing.inline! do
      expect(Itil::Integrations::DocusignHandler.new(@params, @account, @installed_application).notify()).to(be_truthy)
    end
  end

  it 'docusign status rejected case' do
    @params["DocuSignEnvelopeInformation"]["EnvelopeStatus"][:Status] = 'Declined'
    Sidekiq::Testing.inline! do
      expect(Itil::Integrations::DocusignHandler.new(@params, @account, @installed_application).notify()).to_not(be_truthy)
    end
  end
end
