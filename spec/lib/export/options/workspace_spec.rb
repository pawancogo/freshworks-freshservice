# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ::Export::Workspace do
  include ClientHelper
  include WorkspaceHelper

  let(:user) { add_test_agent(@account) }
  let(:portal_url) { "https://example.com/export" }
  let(:type) { 'Workspace' }

  let(:csv_hash) do
    {
      "name" => "Workspace Name",
      "primary_contact_email" => "Contact Email"
    }
  end

  let(:data_hash) do
    [
      ActionController::Parameters.new({ "name" => "value1", "primary_contact_email" => "value2" })
    ]
  end

  let(:params) do
    {
      csv_hash: csv_hash,
      data_hash: data_hash,
      portal_url: portal_url
    }
  end

  subject { described_class.new(params, type) }

  # Portal mapping test data
  let(:portal_name) { Faker::Lorem.sentence(word_count: 1) }
  let(:long_portal_name) { Faker::Lorem.sentence(word_count: 10) }
  let(:portal) { FactoryBot.create(:portal, account: @account, name: portal_name, portal_url: 'export.freshservice.com') }
  let(:long_name_portal) { FactoryBot.create(:portal, account: @account, name: long_portal_name, portal_url: 'verylongportalname.freshservice.com') }
  let(:client_with_portal) { create_client(@account, name: 'Client with Portal', email_domains: ['client1.com']) }
  let(:client_with_long_portal) { create_client(@account, name: 'Client with Long Portal Name', email_domains: ['longclient.com', 'support.longclient.com']) }
  let(:client_without_portal) { create_client(@account, name: 'Client without Portal', email_domains: ['noportal.com']) }

  # Stub portal creation side effects before any portal creation
  before do
    allow(Rails.env).to receive(:staging?).and_return(true)
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
  end

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(@account)

    # Setup workspace form
    workspace_form_setup(@account)

    # Mock for data export instance and failure! call
    dummy_data_export = double('DataExport', failure!: true)
    subject.instance_variable_set(:@data_export, dummy_data_export)

    allow(subject).to receive(:check_and_create_export)
    allow(subject).to receive(:build_file)
    allow(subject).to receive(:hash_url).and_return("hashed_url")
    allow(DataExportMailer).to receive_message_chain(:workspace_export, :deliver_custom).and_return(true)
  end

  describe '#export_data' do
    context 'when successful' do
      it 'calls the required methods' do
        allow(subject).to receive(:build_csv_string).and_return("csv_content")
        expect(subject).to receive(:check_and_create_export).with(type)
        expect(subject).to receive(:build_file).with("csv_content", type)
        expect(DataExportMailer).to receive_message_chain(:workspace_export, :deliver_custom)
        subject.export_data
      end
    end

    context 'when csv_hash is empty' do
      let(:params) { { csv_hash: {}, data_hash: data_hash, portal_url: portal_url } }

      it 'does not build csv string but still creates file' do
        expect(subject).not_to receive(:build_csv_string)
        expect(subject).to receive(:build_file).with("", type)
        subject.export_data
      end
    end

    context 'when an exception occurs' do
      it 'calls failure! on data_export and logs the error' do
        allow(subject).to receive(:build_csv_string).and_raise(StandardError.new("Boom!"))
        expect(NewRelic::Agent).to receive(:notice_error)
        expect(subject.instance_variable_get(:@data_export)).to receive(:failure!).with(a_string_including("Boom!"))
        subject.export_data
      end
    end
  end

  describe '#build_csv_string' do
    it 'returns generated CSV string' do
      allow(subject).to receive(:fetch_workspaces) do |params|
        if params[:page] == 1
          JSON.generate({
                          "workspaces" => [
                            {
                              "id" => 1,
                              "name" => "value1",
                              "state" => "active",
                              "description" => "desc",
                              "updated_at" => Time.current,
                              "additional_info" => {
                                "metadata" => {
                                  "primary_contact" => {
                                    "first_name" => "John",
                                    "last_name" => "Doe",
                                    "email" => "john@example.com",
                                    "phone" => "1234567890"
                                  }
                                },
                                "domain" => ["example.com"],
                                "restricted_domain_users" => false
                              },
                              "custom_fields" => {},
                            }
                          ]
                        })
        else
          nil # simulate no more pages
        end
      end

      csv_content = subject.send(:build_csv_string)
      expect(csv_content).to include("name,primary_contact_email\n")
    end
  end

  describe '#map_csv' do
    it 'processes workspace data into CSV' do
      csv = []
      headers = %w[name primary_contact_email]
      allow(subject).to receive(:fetch_workspaces) do |params|
        if params[:page] == 1
          JSON.generate({
                          "workspaces" => [
                            {
                              "name" => "value1",
                              "additional_info" => {
                                "metadata" => {
                                  "primary_contact" => {
                                    "email" => "value2"
                                  }
                                }
                              },
                              "custom_fields" => {}
                            }
                          ]
                        })
        else
          nil # simulate no more workspaces on other pages
        end
      end

      result = subject.send(:map_csv, csv, headers)
      expect(result.first).to include("value1", nil)
    end
  end

  describe '#process_record' do
    it 'returns processed values from record' do
      headers = %w[name primary_contact_email]
      record = {
        "name" => "Workspace 1",
        "primary_contact_email" => "contact@example.com"
      }
      result = subject.send(:process_record, record, headers)
      expect(result).to eq(["Workspace 1", "contact@example.com"])
    end
  end

  describe '#flatten_workspace' do
    it 'flattens nested workspace hash' do
      workspace = {
        "agent_ids": [],
        "created_at": "2025-06-25T10:08:34+05:30",
        "created_by": 4950,
        "created_by_name": "Aakash Kathiresan (Me)",
        "description": "test",
        "id": 4,
        "metadata": {
          "custom_fields": {
            "cf_customcheck": true,
            "cf_customdrop": 4575602,
            "cf_customnumber": 45,
            "cf_customdecimal": "7.8",
            "cf_customtext": "newText",
            "cf_custompara": "newPara",
            "cf_customurl": "https://share-accakspartans.freshspartans.com/a/clients/new"
          },
          "email_domains": %w[client4.com test.com],
          "location": {
            "address": {
              "line1": "Japan",
              "line2": "test",
              "city": "Tokyo",
              "state": "Tokyo",
              "country": "Japan",
              "zipcode": "090909"
            },
            "contact_name": "tokyo",
            "created_at": "2025-06-25T10:09:30+05:30",
            "email": "tokyo@tokyo.com",
            "id": 6681,
            "name": "tokyo",
            "phone": "1231",
            "primary": false,
            "updated_at": "2025-06-25T10:10:20+05:30",
            "workspace_id": 4
          },
          "primary_contact": {
            "first_name": "aakash",
            "last_name": "kathiresan",
            "email": "cleintone@yopmail.com",
            "phone": "12345"
          },
          "support_portal": "test",
          "support_portal_id": "test"
        },
        "name": "client4",
        "preferences": {},
        "restricted": false,
        "state": "active",
        "updated_at": "2025-06-25T10:08:34+05:30",
        "workspace_logo": "test"
      }.as_json

      result = subject.send(:flatten_workspace, workspace)
      expect(result["email_domains"]).to eq('client4.com, test.com')
    end

    it 'flattens nested workspace hash' do
      workspace = {
        "agent_ids": [],
        "created_at": "2025-06-25T10:08:34+05:30",
        "created_by": 4950,
        "created_by_name": "Aakash Kathiresan (Me)",
        "description": "test",
        "id": 4,
        "metadata": {
          "email_domains": nil,
        },
        "name": "client4",
        "preferences": {},
        "restricted": false,
        "state": "active",
        "updated_at": "2025-06-25T10:08:34+05:30",
        "workspace_logo": "test"
      }.as_json

      result = subject.send(:flatten_workspace, workspace)
      expect(result["email_domains"]).to eq(nil)
    end

    context 'with portal mapping', account_mode: :msp do
      let(:workspace_with_portal) do
        {
          "id" => 1,
          "name" => "Client with Portal",
          "state" => "active",
          "description" => "A client with portal mapping",
          "updated_at" => Time.current,
          "metadata" => {
            "support_portal" => {
              "name" => portal_name,
              "portal_url" => "https://export.freshservice.com"
            },
            "primary_contact" => {
              "first_name" => "John",
              "last_name" => "Doe",
              "email" => "john@example.com",
              "phone" => "1234567890"
            },
            "email_domains" => ["client1.com"],
            "custom_fields" => {}
          }
        }.as_json
      end

      let(:workspace_without_portal) do
        {
          "id" => 2,
          "name" => "Client without Portal",
          "state" => "active",
          "description" => "A client without portal mapping",
          "updated_at" => Time.current,
          "metadata" => {
            "support_portal" => {},
            "primary_contact" => {
              "first_name" => "Jane",
              "last_name" => "Smith",
              "email" => "jane@example.com",
              "phone" => "0987654321"
            },
            "email_domains" => ["noportal.com"],
            "custom_fields" => {}
          }
        }.as_json
      end

      it 'includes portal name and URL without https for clients with portal mapping', testID: %w(61763248 61763249) do
        result = subject.send(:flatten_workspace, workspace_with_portal)

        expect(result).to include(
          'portal_name' => portal_name,
          'portal_url' => 'export.freshservice.com'
        )
      end

      it 'show nil for portal name and URL for clients without portal mapping', testID: %w(61763250 61763251) do
        result = subject.send(:flatten_workspace, workspace_without_portal)

        expect(result["portal_name"]).to be_nil
        expect(result["portal_url"]).to be_nil
      end

      it 'handles long portal names correctly' do
        workspace_with_long_portal = workspace_with_portal.deep_dup
        workspace_with_long_portal["metadata"]["support_portal"]["name"] = long_portal_name
        workspace_with_long_portal["metadata"]["support_portal"]["portal_url"] = "verylongportalname.freshservice.com"

        result = subject.send(:flatten_workspace, workspace_with_long_portal)

        expect(result).to include(
          'portal_name' => long_portal_name,
          'portal_url' => 'verylongportalname.freshservice.com'
        )
      end
    end
  end

  describe 'export fields configuration', account_mode: :msp do
    before do
      allow_any_instance_of(ExportCsvUtil).to receive(:current_account).and_return(@account)
    end

    let(:export_fields) { subject.send(:export_workspace_fields) }

    it 'includes portal mapping fields', testID: '61763260' do
      expect(export_fields).to include(
        hash_including(
          value: 'portal_name',
          label: I18n.t('export_data.workspace.mapped_support_portal_name'),
          default_field: true
        ),
        hash_including(
          value: 'portal_url',
          label: I18n.t('export_data.workspace.mapped_support_portal_url'),
          default_field: true
        )
      )
    end
  end

  it 'initializes with empty csv_hash if param is nil' do
    service = described_class.new({ csv_hash: nil, data_hash: [] }, 'workspace')
    expect(service.instance_variable_get(:@csv_hash)).to eq({})
  end

  it 'unescapes html when header ends with current account id' do
    account_id = Account.current.id
    headers = { "name_#{account_id}" => "Workspace Name" }
    service = described_class.new({ csv_hash: headers, data_hash: [] }, 'workspace')

    allow(service).to receive(:map_csv).and_return(nil)
    allow(service).to receive(:unescape_html).and_return("Unescaped")
    service.send(:build_csv_string)
  end

  it 'calls workspace filter and renders blueprint' do
    filter_instance = instance_double(Filter::WorkspaceEsFilter)
    allow(Filter::WorkspaceEsFilter).to receive(:new).and_return(filter_instance)
    allow(filter_instance).to receive(:filter).and_return([["workspace_data"], nil])
    allow(WorkspaceService::Manager).to receive_message_chain(:get_service, :fetch_view).and_return("view")

    # Loosen argument matching to avoid keyword-vs-hash conflict
    allow(WorkspaceBlueprint).to receive(:render).with(any_args).and_return("rendered_data")

    result = subject.send(:fetch_workspaces, { page: 1, per_page: 1, data_hash: [] })
    expect(result).to eq("rendered_data")
  end

  it 'calls workspace filter and renders blueprint with nil data' do
    filter_instance = instance_double(Filter::WorkspaceEsFilter)
    allow(Filter::WorkspaceEsFilter).to receive(:new).and_return(filter_instance)
    allow(filter_instance).to receive(:filter).and_return([[], nil])
    allow(WorkspaceService::Manager).to receive_message_chain(:get_service, :fetch_view).and_return("view")

    # Loosen argument matching to avoid keyword-vs-hash conflict
    allow(WorkspaceBlueprint).to receive(:render).with(any_args).and_return("rendered_data")

    result = subject.send(:fetch_workspaces, { page: 1, per_page: 1, data_hash: [] })
    expect(result).to eq(nil)
  end
end
