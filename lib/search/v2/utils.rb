module Search::V2::Utils
  MODELS_TO_V2_NAMES  = { 
                          'Itil::CustomReport'                => 'report',
                          'Admin::CannedResponses::Response'  => 'cannedresponse',
                          'Catalog::Item'                     => 'catalogitem',
                          'Itil::ChangeNote'                  => 'changenote',
                          'Itil::ProblemNote'                 => 'problemnote',
                          'Itil::ReleaseNote'                 => 'releasenote',
                          'Workflow::WorkflowEvent'           => 'workflow',
                          'Cmdb::Application'                 => 'softwareapplication',
                          'Directory::Software'               => 'saasproduct',
                          'Helpdesk::Archived::Ticket'        => 'archiveticket',
                          'Helpdesk::Archived::Note'          => 'notearchived',
                          'Catalog::Archived::RequestedItem'  => 'riarchived',
                          'Itil::ChangeCause'                 => 'change',
                          'Helpdesk::ArchivedDB::Ticket'      => 'ticket',
                          'Catalog::RequestedDocument'        => 'requesteddocument',
                          'Itil::ItTask'                      => 'task'
                        }
  MODEL_NAME_MAPPING = {
    'Itil::ChangeCause' => 'Itil::Change',
    "Helpdesk::ArchivedDB::Ticket" => "Helpdesk::Ticket"
  }

  ARCHIVED_MODEL_PAYLOAD = {
    'Helpdesk::Archived::Ticket'       => 'archived_ticket',
    'Helpdesk::Archived::Note'         => 'archived_note',
    'Catalog::Archived::RequestedItem' => 'archived_requested_item',
    'Helpdesk::ArchivedDB::Ticket'     => 'ticket_archived'
  }

  ARCHIVED_DESTROY_MODEL = {
    'Helpdesk::Note'                   => 'note_archived',
    'Catalog::RequestedItem'           => 'requested_item_archived'
  }

  ARCHIVED_PAYLOAD_TYPE = %w[ticket_archived note_archived requested_item_archived]

  def send_to_esv2(force_count_write=false)
    send_to_esv2_worker("update",true,force_count_write)
  end

  # action is always update for creating document in v2 service.
  def send_to_esv2_worker(action, create_es_document = false, force_count_write = false)
    return if !create_es_document && action.eql?("update") && self.respond_to?(:esv2_fields_updated?) && !self.esv2_fields_updated?
    message = construct_message(action, force_count_write)
    Search::V2::Utils.enqueue_v2_worker(message)
  end

  # directly push data to search without enqueuing job
  def direct_send_to_esv2(action, create_es_document = false, force_count_write = false)
    return if !create_es_document && action.eql?("update") && respond_to?(:esv2_fields_updated?) && !esv2_fields_updated?
    message = construct_message(action, force_count_write)
    SearchV2::SearchPoller.new.perform(message.symbolize_keys!)
  end

  def self.enqueue_by_id(id, account_id, klass_name, data = nil, uuid = nil)
    doc_type  = klass_name.demodulize.downcase
    message   = Search::V2::Utils.skeleton_message(doc_type, 'update', account_id, uuid)
    params    = Search::V2::Utils.load_v2_format(id, klass_name, doc_type, account_id)
    params['data'] = data if data
    message["#{doc_type}_properties"].deep_merge!(params)
    Search::V2::Utils.enqueue_v2_worker(message)
  end

  def self.enqueue_v2_worker(message)
    begin
      LoadBalancedSidekiqWorker.enqueue(SearchV2::SearchPoller, message)
      if message['action'].eql?('destroy') && BaseRedis.smembers(Redis::RedisKeys::COUNT_CLUSTER_MIGRATION_IN_PROGRESS).include?(Account.current.id.to_s)
        LoadBalancedSidekiqWorker.enqueue_in(5.minutes,SearchV2::SearchPoller, message)
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
    end
  end

  def self.enqueue_workflow_to_es(id, account_id, action = 'update', uuid = nil)
    doc_type  = 'workflow'
    message   = Search::V2::Utils.skeleton_message(doc_type, action, account_id, uuid)
    params    = Search::V2::Utils.load_v2_format(id, "Workflow::WorkflowEvent", doc_type, account_id, nil, action)
    message["#{doc_type}_properties"].deep_merge!(params)
    message[:account_id] = account_id
    message[:acts_as_tenant] = true
    #GlobalSidekiqWorker.enqueue(SearchV2::SearchPoller, message) #can also be used
    SidekiqWorker.enqueue(SearchV2::WorkflowEsv2Worker, message)
  end

  def generate_payload_type(model_object, action)
    payload_key = ARCHIVED_MODEL_PAYLOAD[model_object.class.name]
    if model_object.class.name.eql?("Helpdesk::Note")
      payload_key = ARCHIVED_DESTROY_MODEL[model_object.class.name] if ARCHIVED_MODEL_PAYLOAD[model_object.notable_type].eql?('ticket_archived')
    end
    if model_object.class.name.eql?("Catalog::RequestedItem")
      payload_key = ARCHIVED_DESTROY_MODEL[model_object.class.name] if model_object.archived_service_request
    end
    return "#{model_object.central_v2_target}_#{model_object.central_v2_operation}" unless payload_key
    case action
    when 'destroy'
      ARCHIVED_PAYLOAD_TYPE.include?(payload_key) ? "#{payload_key}" : "#{payload_key}_#{action}"
    when 'update'
      "#{payload_key}_create"
    else
      "#{payload_key}_#{action}"
    end
  end

  def get_document_type(model_object)
    klass_name = model_object.is_a?(Itil::Note) ? "#{model_object.notable_type}Note" : model_object.class.to_s
    MODELS_TO_V2_NAMES[klass_name] || klass_name.demodulize.downcase
  end

  def model_properties(model_object, action, doc_type, force_count_write=false)
    klass_name = MODEL_NAME_MAPPING.fetch(model_object.class.to_s, model_object.class.name)
    parent_id   = Search::Utils::PARENT_BASED_ROUTING[klass_name]
    parent_id   = model_object.send(parent_id) if parent_id
    url         = model_object.try(:url)
    type        = doc_type
    account_id  = Account.current.try(:id) || model_object.account_id
    count_index_update = action.eql?('destroy'.freeze) || force_count_write || 
    (::Dashboard::Constants::COUNT_DOCUMENTS_BY_MODEL[klass_name] and
    model_object.respond_to?(:count_fields_updated?) and self.count_fields_updated?)
    Search::V2::Utils.load_v2_format(model_object.id, klass_name, type, account_id, parent_id, action,count_index_update, url)
  end

  def construct_message(action, force_count_write = false)
    doc_type = get_document_type(self)
    uuid = Search::V2::Utils.message_uuid(event_uuid, generate_payload_type(self, action))
    message = Search::V2::Utils.skeleton_message(doc_type, action, Account.current.try(:id) || account_id, uuid)
    message["#{doc_type}_properties"].deep_merge!(model_properties(self, action, doc_type, force_count_write))
    message
  end

  def self.load_v2_format(model_id, klass_name, type, account_id, parent_id=nil, action='update', count_index_update=false, url=nil)
    Hash.new.tap do |params|
      params['document_id']   =  model_id
      params['account_id']    =  account_id
      params['klass_name']    =  klass_name
      params['type']          =  type
      params['action']        =  action
      if parent_id
        params['routing_id']  =  account_id
        params['parent_id']   =  parent_id
      end
      params['url'] = url if url
      if count_index_update
        params['count_document'] = ::Dashboard::Constants::COUNT_DOCUMENTS_BY_MODEL[klass_name]
      end
    end
  end

  def self.skeleton_message(doc_type, action, account_id, uuid = nil)
    Hash.new.tap do |params|
      params["object"]                =  doc_type
      params["action"]                =  action
      params["action_epoch"]          =  Time.zone.now.to_f
      params["uuid"]                  =  uuid
      params["account_id"]            =  account_id
      params["#{doc_type}_properties"]   =  {}
    end
  end

  def self.message_uuid(event_uuid, payload_type)
    event_uuid.blank? ? Search::V2::Utils.log_and_generate_uuid(payload_type) : "#{event_uuid}-#{payload_type}"
  end

  def self.log_and_generate_uuid(payload_type)
    uuid = UUIDTools::UUID.timestamp_create.hexdigest
    Rails.logger.info("uuid=#{uuid},payload_type=#{payload_type},a=#{Account.current.id},c=#{Thread.current[:controller_path]},message_uuid=#{Thread.current[:message_uuid]}")
    uuid
  end
end
