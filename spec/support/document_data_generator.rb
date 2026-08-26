# frozen_string_literal: true

# require 'kafka'
require 'json'

module DocumentDataGenerator
  TYPES = { text: 1, dropdown: 2, checkbox: 5, paragraph: 6, date_time: 7, number: 8, decimal: 13, multi_select_dropdown: 18, lookup: 20 }

  module_function

  def get_column_name(form, field_name)
    field = form.fields.find { |f| f.name == field_name }
    field ? field.column_name : nil
  end

  def create_document_template(options)
    template = DocumentTemplate.new(name: options[:name], attachment: Itil::Attachment.last)
    template.account_id = Account.current.id
    form = template.build_form
    form.fields = options[:fields]
    form.save!
    template.save!
    template.update_column(:id, options[:id]) if options[:id]
    template
  end

  def truncate_tables
    DocumentTemplateForm.find_each(&:destroy)
    ActiveRecord::Base.connection.execute('TRUNCATE TABLE document_templates')
    ActiveRecord::Base.connection.execute('TRUNCATE TABLE catalog_requested_documents')
    ActiveRecord::Base.connection.execute('TRUNCATE TABLE document_template_forms')
    ActiveRecord::Base.connection.execute('TRUNCATE TABLE requested_document_values')
    _existing_docs = Catalog::RequestedDocument.where(account_id: Account.current.id)
    # existing_docs.each { |d| d.delete_document_analytics }
    `curl -X POST "http://localhost:9102/freshservice_requesteddocument/_delete_by_query" -H "Content-Type: application/json" -d '{"query": {"match_all": {}}}'`
    `curl -X POST "http://localhost:9200/fs_requesteddocumentanalytics_ssd_p1s1v1/_delete_by_query" -H "Content-Type: application/json" -d '{"query": {"match_all": {}}}'`
    `curl -X POST "http://localhost:9102/_refresh"`
    `curl -X POST "http://localhost:9200/_refresh"`
  end

  def index_documents
    existing_docs = Catalog::RequestedDocument.where(account_id: Account.current.id)
    # for filter service
    # existing_docs.each { |d| d.send_document_analytics }
    # for search service
    Sidekiq::Testing.inline! do
      existing_docs.each(&:update_es_index)
    end
    `curl -X POST "http://localhost:9102/_refresh"`
    `curl -X POST "http://localhost:9200/_refresh"`
  end

  def create_minimal_requested_item(options)
    # Create a minimal service request ticket
    service_request = Helpdesk::Ticket.new(
      account_id: Account.current.id,
      requester_id: User.current.id,
      ticket_type: 'Service Request',
      subject: 'Auto-generated for requested document',
      workspace_id: options[:workspace_id] || 2,
      status: 2,
      source: 2,
      priority: 1
    )
    service_request.save!

    # Use existing catalog item or first available one
    catalog_item = Catalog::Item.where(account_id: Account.current.id).first

    # Create the requested item
    requested_item = Catalog::RequestedItem.new(
      account_id: Account.current.id,
      service_request_id: service_request.id,
      item_id: catalog_item.id,
      is_parent: true,
      stage: 1
    )
    requested_item.save!
    requested_item
  end

  def create_catalog_requested_document(options)
    doc = build_requested_document(options)
    doc.save!
    apply_document_overrides(doc, options)
    doc.assign_attributes(options[:custom_fields] || {})
    doc.save!
    doc.reload
  end

  def build_requested_document(options)
    doc = Catalog::RequestedDocument.new
    doc.assign_attributes(requested_document_attributes(options))
    doc.esign_app_id = options[:esign_app_id] if options[:esign_app_id]
    doc
  end

  def requested_document_attributes(options)
    {
      account_id: Account.current.id,
      template_id: options[:template_id],
      user_id: options[:user_id],
      owner_id: options[:owner_id],
      group_id: options[:group_id],
      workspace_id: options[:workspace_id],
      restricted: options[:restricted],
      active: options[:active],
      status: options[:status],
      requested_item_id: options[:requested_item_id] || create_minimal_requested_item(options).id,
      generated_at: options[:generated_at],
      signed_at: options[:signed_at]
    }
  end

  def apply_document_overrides(doc, options)
    field = doc.flexifield_0
    doc.update_column(:id, options[:id]) if options[:id]
    field.update_column(:requested_document_id, options[:id]) if options[:id]
    doc.update_column(:created_at, options[:created_at]) if options[:created_at]
    doc.update_column(:updated_at, options[:updated_at]) if options[:updated_at]
  end

  def form_field(name, label, type, options = {})
    {
      name: name,
      label: label,
      type: TYPES[type],
      column_type_blob: true,
      default: false,
      required: false
    }.merge(options)
  end

  def build_search_fql(search_term, fields)
    return '' if search_term.blank? || fields.blank?

    field_list = fields.map do |f|
      f[:boost].present? ? "#{f[:name]}^#{boost}" : f[:name]
    end

    "~#{field_list}:'#{search_term}'"
  end

  def build_search_fql(search_term, fields)
    return '' if search_term.blank? || fields.blank?

    field_list = fields.map do |name, boost|
      boost.present? ? "#{name}^#{boost}" : name
    end

    "~#{field_list.join(',')}:'#{search_term}'"
  end

  def search_fields
    fields = { name: 10, document_template_name: 5, requester_name: 3 }
    str_fields = (1..100).map { |i| ['cf_str%02d' % i, nil] }.to_h
    text_fields = (1..15).map { |i| ['cf_text%02d' % i, nil] }.to_h
    fields.merge!(str_fields).merge!(text_fields)
  end

  def search(search_term, fql, query_params)
    fql = Search::Fql.create_from_query(build_search_fql(search_term, search_fields)).f_and(fql) if search_term.present?

    payload = {
      search_term: '',
      documents: ['requesteddocument'],
      context: 'fullTextSearch',
      params: {},
      per_page: 30,
      page: 1,
      sort_by: query_params.sort_by,
      sort_direction: query_params.sort_order,
      freshquery: fql.to_s
    }
    results = SearchService::Client.new(Account.current.id).query(
      payload.to_json,
      '669d3afd-3b18-42ef-a239-77102163830b',
      { search_type: 'fullTextSearch_requested_documents', timeout: 10 }
    )
    results.records
  end

  def search(search_term, fql)
    fql = Search::Fql.create_from_query(build_search_fql(search_term, search_fields)).f_and(fql) if search_term.present?

    payload = {'search_term' => search_term, 'query_contexts' => [{'documents' => ['ticket'], 'context' => 'ticketsGlobalSearch', 'params' => {}, 'freshquery' => '(workspace_id:2)', 'tag' => nil}, {'documents' => ['journeyrequest'], 'context' => 'fullTextSearch', 'params' => {}, 'freshquery' => '', 'tag' => nil}, {'documents' => ['problem'], 'context' => 'problemsGlobalSearch', 'params' => {}, 'freshquery' => '(workspace_id:2)', 'tag' => nil}, {'documents' => ['change'], 'context' => 'changesGlobalSearch', 'params' => {}, 'freshquery' => '(workspace_id:2)', 'tag' => nil}, {'documents' => ['release'], 'context' => 'releasesGlobalSearch', 'params' => {}, 'freshquery' => '(workspace_id:2)', 'tag' => nil}, {'documents' => ['configitem'], 'context' => 'assetsGlobalSearch', 'params' => {}, 'freshquery' => '(workspace_id:2)', 'tag' => nil}, {'documents' => ['contract'], 'context' => 'contractsGlobalSearch', 'params' => {}, 'freshquery' => '(workspace_id:2)', 'tag' => nil}, {'documents' => ['article'], 'context' => 'solutionsGlobalSearch', 'params' => {}, 'freshquery' => 'workspace_id:1,2 AND ( folder_visibility:1 OR folder_visibility:2 OR folder_visibility:3 OR folder_visibility:4 OR folder_visibility:6 OR folder_visibility:5  OR ( folder_visibility:7 AND ( group_folder_workspace_ids:1 OR group_folder_workspace_ids:2 ) ) )', 'tag' => nil}, {'documents' => ['user'], 'context' => 'contactsGlobalSearch', 'params' => {}, 'freshquery' => nil, 'tag' => nil}, {'documents' => ['department'], 'context' => 'departmentGlobalSearch', 'params' => {}, 'freshquery' => nil, 'tag' => nil}, {'documents' => ['purchaseorder'], 'context' => 'purchaseOrderSearch', 'params' => {}, 'freshquery' => 'workspace_id:2', 'tag' => nil}, {'documents' => ['requesteddocument'], 'context' => 'fullTextSearch', 'params' => {}, 'freshquery' => '(workspace_id:2) AND (workspace_id:2 AND restricted: false)', 'tag' => 'fullTextSearch_requested_documents'}, {'documents' => ['user'], 'context' => 'agentsGlobalSearch', 'params' => {'user_exclude_id' => 1}, 'freshquery' => nil, 'tag' => nil}], 'limit' => 10}
    template_names = %w[ticketsGlobalSearch fullTextSearch problemsGlobalSearch changesGlobalSearch releasesGlobalSearch assetsGlobalSearch contractsGlobalSearch solutionsGlobalSearch contactsGlobalSearch departmentGlobalSearch purchaseOrderSearch fullTextSearch_requested_documents agentsGlobalSearch]

    payload['query_contexts'].find { |q| q['tag'] == 'fullTextSearch_requested_documents' }['freshquery'] = fql.to_s

    result = SearchService::Client.new(Account.current.id).multi_query(
      payload.to_json,
      '669d3afd-3b18-42ef-a239-77102163830b',
      { search_type: template_names.join(', '), timeout: 30 }
    )
    result.records['results']
  end

  def push_to_kafka(doc)
    topic = 'freshservice-hr-data-management'
    kafka = Kafka.new('localhost:9098')
    producer = kafka.producer

    begin
      options = doc.collect_properties_v2
      options[:view] = :v2
      payload = CentralBlueprint.render_as_hash(doc, options)
      producer.produce(payload.to_json, topic: topic, partition: 0)
      producer.deliver_messages
      puts 'Message sent successfully'
    ensure
      producer.shutdown
    end
  end
end
