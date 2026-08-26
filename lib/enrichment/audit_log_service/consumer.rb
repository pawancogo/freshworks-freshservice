class Enrichment::AuditLogService::Consumer < Enrichment::AbstractConsumer

  def get_model(model)
    Enrichment::AuditLogService::Models::Factory.build(model)
  end

  def type
    :audit_log_service
  end

  def is_enabled?(current_account_id=0)
    true
  end

  def get_required_url(args)
    if args[:sub_type]
      FreshpipeServiceConfig[:consumers][type][args[:sub_type]][:url] % args.to_hash.symbolize_keys
    else
      "#{super}/#{args[:request_uri]}"
    end
  end

  def get_query_params(args)
    args[:query_params]
  end

  class PostEnricher
    def enrich(response,args={})
      AuditLog::Transformer.new(response).transform
    end
  end

end
