# frozen_string_literal: true

module DocumentGeneratorHelper
  include Catalog::ItemHelper

  def build_doc_template(options = {})
    @document = Account.current.document_templates.new(name: options[:name] || Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), account_id: @account.id)
    @document.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    @document.state = options[:state] || :inactive
    @document.configs = options[:configs].as_json if options[:configs].present?
    @document.attachment = build_fixture_attachment('tables.docx') if options[:attachment]
    @document.esign_app_id = options[:esign_app_id]
    @document.storage_app_id = options[:storage_app_id] if options[:storage_app_id].present?
    @document.storage_config = options[:storage_config].as_json if options[:storage_config].present?
    @document.save
    @document
  end

  def esign_apps
    [
      {
        id: 10151,
        name: 'DocuSign - Orch',
        esign_provider_name: 'docusign_esign',
        description: 'Perform operations on DocuSign account, users, envelopes and documents.',
        icon_url: 'https://d249vn4yjsumk0.cloudfront.net/images/15101/live_cover_art/original/Docusign__1_.png',
        installed_app_id: '1014423',
        esign_enabled: true,
        app_enabled: true,
        show_upgrade: true
      }
    ]
  end

  def build_attachment(filename, namespace = 'itil_attachments', content = '')
    tmpdir = Dir.mktmpdir
    File.open(File.join(tmpdir, filename), 'w+') { |f| f.write(content) }
    file = fixture_file_upload("#{tmpdir}/#{filename}", 'text/plain', :binary)
    @attachment = @account.safe_send(namespace).build({content: file})
    @attachment.content_file_size = Faker::Number.number(digits: 3)
    @attachment.skip_virus_detection = true
    @attachment.save
  end

  def build_fixture_attachment(fixture_path, namespace = :itil_attachments, options = {})
    file = fixture_file_upload(fixture_path, 'text/plain', :binary)
    attachment = @account.safe_send(namespace).build({content: file})
    attachment.content_file_size = Faker::Number.number(digits: 3)
    attachment.skip_virus_detection = true
    attachment.attachable_type = options[:attachable_type] if options[:attachable_type]
    attachment.attachable_id = options[:attachable_id] if options[:attachable_id]
    attachment.save
    attachment
  end

  def build_catalog_item(options = {})
    service_category = create_service_category(workspace_id: options[:workspace_id])
    create_service_item(service_category.id, { workspace_id: options[:workspace_id], template_id: options[:template_id], configs: options[:configs]&.as_json })
  end

  def build_requested_item(options = {})
    service_request = create_service_request({workspace_id: options[:workspace_id]})
    create_catalog_requested_item(service_request.id, options[:catalog_item_id], 0, Catalog::ItemConstants::ITEM_TYPE[:document])
  end

  def build_signature_usage(requested_item, options = {})
    signature_usage = SignatureUsage.find_or_initialize_by(sign_request_id: options[:signature_request_id])
    signature_usage.assign_attributes(ticket_id: requested_item.service_request_id, status: :pending, workspace_id: requested_item.service_request.workspace_id, requested_item_id: requested_item.id)
    signature_usage.save
  end

  def build_request_item(configs = nil)
    configs ||= {
      auto_gen_document: true,
      subject: 'Request for {{requested_for}} : {{item.name}}',
      doc_field_mapping: {
        '{{current.date}}' => '{{current_date}}',
        '{{bank_address}}' => 'Bank Name'
      },
    }
    @catalog_item = build_catalog_item({ workspace_id: @primary_ws.display_id, template_id: @document.id, configs: configs })
    @catalog_requested_item = build_requested_item({ workspace_id: @primary_ws.display_id, catalog_item_id: @catalog_item.id })
  end

  def build_signer(order: 0, options: {})
    {
      name: options[:name] || Faker::Name.name,
      id: Faker::Number.number(digits: 5).to_i,
      x: Faker::Number.number(digits: 5).to_i,
      y: Faker::Number.number(digits: 5).to_i,
      height: Faker::Number.number(digits: 4).to_i,
      width: Faker::Number.number(digits: 4).to_i,
      order: order,
      page: Faker::Number.number(digits: 5).to_i
    }
  end

  # rubocop:disable Metrics/MethodLength, Cop/CopDisableFinder
  def mock_document_template_create_hypertail_response
    changes ||= {
      "name": [nil, Faker::Lorem.word],
      "description": [nil, Faker::Lorem.paragraph],
      "attachment": {
        "name": [nil, 'manual_document.docx'],
      },
      "configs": {
        "signature_info": {
          "add": [
            { "name": 'Signee 1', "order": 0 },
            { "name": 'Signee 2', "order": 1 },
          ]
        }
      },
      "esign_app_id": [nil, 10151],
      "esign_app_name": [nil, 'docusign_esign'],
      "storage_app_id": [nil, 697728],
      "storage_app_name": [nil, 'sharepoint_document'],
      "updated_at": [
        '2024-11-18T05:59:32-05:00',
        '2024-11-18T06:15:39-05:00'
       ]
    }
    {
      "actor": { "type": '0', "id": @agent.id, "name": @agent.name },
      "timestamp": 3.days.ago.to_f,
      "action": 'create',
      "ip_address": IPAddr.new(rand(2**32), Socket::AF_INET).to_s,
      "content": {
        "type": 'doc',
        "properties": {
          "id": '1',
          "name": Faker::Lorem.word,
          "description": Faker::Lorem.paragraph,
          "associations": {
            "attachment": {
              "name": 'manual_document.docx',
            }
          }
        },
        "changes": changes
      }
    }
  end

  def build_requested_document(options = {})
    requested_document = Account.current.catalog_requested_documents.new(template_id: options[:template_id], user_id: options[:user_id])
    requested_document.assign_attributes(active: true, requested_item_id: options[:requested_item_id], status: options[:status])
    requested_document.note_id = options[:note_id] if options[:note_id].present?
    requested_document.signature_request_id = SecureRandom.hex
    requested_document.signature_meta = { body: Faker::Lorem.sentence, from_email: Faker::Internet.email }
    requested_document.esign_app_id = options[:esign_app_id].to_i if options[:esign_app_id].present?
    requested_document.storage_app_id = options[:storage_app_id] if options[:storage_app_id].present?
    requested_document.storage_status = options[:storage_status] if options[:storage_status].present?
    requested_document.meta = options[:meta].as_json if options[:meta].present?
    requested_document.draft_attachments = [build_fixture_attachment('tables.docx')] if options[:attachment]
    requested_document.direct_attachment = build_fixture_attachment('tables.docx') if options[:direct_attachment]
    requested_document.save
    requested_document
  end

  def build_signature_request(options = {})
    signature_request = Account.current.signature_requests.new
    signature_request.name = Faker::Lorem.words(number: 3).join(' ')
    signature_request.email_id = Faker::Internet.email
    signature_request.state = :awaiting_signature
    signature_request.meta_info = options[:meta] || {}
    signature_request.deleted = false
    signature_request.sign_request_id = options[:sign_request_id] || SecureRandom.hex
    signature_request.signature_id = options[:signature_id] || SecureRandom.hex
    signature_request.requested_item_id = options[:requested_item_id]
    signature_request.save
    signature_request
  end

  def mock_document_template_update_hypertail_response(action)
    changes ||= {
      "name": [Faker::Lorem.word, Faker::Lorem.word],
      "description": [Faker::Lorem.paragraph, Faker::Lorem.paragraph],
      "attachment": {
        "name": [nil, Faker::Lorem.word],
      },
      "configs": {
        "signature_info": {
          "add": [
            { "name": 'Signee 3', "order": 1 }
          ],
          "reorder": [
            { "name": 'Signee 2', "order": [1, 0] }
          ],
          "remove": [
            { "name": 'Signee 1', "order": 0 }
          ]
        }
      },
      "esign_app_id": [nil, 10151],
      "esign_app_name": [nil, 'docusign_esign'],
      "storage_app_id": [nil, 697728],
      "storage_app_name": [nil, 'sharepoint_document'],
      "storage_config": [nil, { 'storage_path' => '/documents' }],
      "state": %w[inactive active],
      "updated_at": [
        '2024-11-18T05:59:32-05:00',
        '2024-11-18T06:15:39-05:00'
       ]
    }
    {
      "actor": { "type": '0', "id": @agent.id, "name": @agent.name },
      "timestamp": 3.days.ago.to_f,
      "action": action,
      "ip_address": IPAddr.new(rand(2**32), Socket::AF_INET).to_s,
      "content": {
        "type": 'doc',
        "properties": {
          "id": '1',
          "name": Faker::Lorem.word,
          "description": Faker::Lorem.paragraph,
          "associations": {
            "attachment": {
              "name": 'manual_document.docx',
            }
          }
        },
        "changes": changes
      }
    }
  end

  def mock_storage_app_placeholders
    [
      {
        name: 'requester',
        label: 'Requester',
        placeholders: [
          {
            group: 'Basic Information',
            placeholders: [
              {
                name: 'ticket_requester_name',
                label: 'Name',
                value: '{{ticket.requester.name}}',
                dom_type: 'text'
              },
              {
                name: 'ticket_requester_email',
                label: 'Email',
                value: '{{ticket.requester.email}}',
                dom_type: 'text'
              }
            ]
          }
        ]
      },
      {
        name: 'requested_for',
        label: 'Requested For',
        placeholders: [
          {
            group: 'Basic Information',
            placeholders: [
              {
                name: 'ticket_requested_for_name',
                label: 'Name',
                value: '{{ticket.requested_for.name}}',
                dom_type: 'text'
              },
              {
                name: 'ticket_requested_for_email',
                label: 'Email',
                value: '{{ticket.requested_for.email}}',
                dom_type: 'text'
              }
            ]
          }
        ]
      }
    ]
  end

  # rubocop:enable Metrics/MethodLength, Cop/CopDisableFinder

  def mock_document_template_destroy_hypertail_response
    {
      "actor": { "type": '0', "id": @agent.id, "name": @agent.name },
      "timestamp": 3.days.ago.to_f,
      "action": 'destroy',
      "ip_address": IPAddr.new(rand(2**32), Socket::AF_INET).to_s,
      "content": {
        "type": 'doc',
        "properties": {
          "id": '1',
          "name": Faker::Lorem.word,
          "description": Faker::Lorem.paragraph,
          "associations": {
            "attachment": {
              "name": 'manual_document.docx',
            }
          },
         "esign_app_id": 10151
        },
        "changes": {}
      }
    }
  end

  class MockLambdaResponse
    attr_reader :status_code
    def initialize(file_content, status_code)
      @file_bytes = file_content
      @status_code = status_code
    end
    def payload
      Payload.new(@file_bytes)
    end
    class Payload
      def initialize(file_content)
        @file_bytes = file_content
      end
      def string
        { fileBytes: @file_bytes }.to_json
      end
    end
  end

  class FileObj
    def initialize(url)
      @url = url
    end

    def open
      File.open(@url, 'rb')
    end

    def path
      @url
    end
  end

  class MockDropBoxResponse
    attr_reader :args
    def initialize(args = {})
      @args = args
    end

    def body
      return signature_request_response.as_json if success? && args[:body].blank?
      args[:body]
    end

    def status
      args[:status]
    end

    def success?
      status == 200
    end

    def meta_data
      {
        attachment_id: args[:attachment_id],
        account_id: args[:account_id],
        requester_note_meta: args[:requester_note_meta],
        requested_item_id: args[:requested_item_id]
      }
    end

    def signature_request_response
      {
        signature_request: {
          signature_request_id: args[:sign_request_id],
          metadata: meta_data,
          signatures: args[:signatures]
        }
      }
    end
  end
end
