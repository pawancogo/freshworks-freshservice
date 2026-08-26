# frozen_string_literal: true

class FreshpipeServices::PushToCentral < FreshpipeServices::BaseService
	class CentralServerError < StandardError
		def initialize(msg = 'Central error code 5xx')
			super
		end
	end
	attr_reader :payload_type
	attr_accessor :payload

	MODULE_CLASS_NAMES = %w(Itil::ChangeField Itil::ReleaseField Itil::ProblemField Itil::ItTask Helpdesk::TicketField Solution::Article Solution::Folder Solution::Category).freeze

	SKIP_HEAVY_FIELDS = %w(article_view article_feedback similar_ticket_suggestion).freeze
	SKIP_ASSOCIATIONS = %w(similar_ticket_suggestion itam_cmdb_request_create itam_cmdb_request_destroy).freeze

	# payload_type is configured in AMS as well.
	# do not change this.
	def initialize(payload_type)
		@payload_type = payload_type || :central_v2
	end

	# @public API, called from Sidekiq
	def perform(options)
		if options.delete(:skip_payload_building)
			@payload = options
		else
			build_payload(options)
		end
	return unless payload
	res = make_request
	raise FreshpipeServices::PushToCentral::CentralServerError if res && res.code >= 500
	return unless res
	log_args = [
	  payload.dig(:payload, :uuid),
	  Account.current&.id,
	  res.code,
	  options[:payload_type],
	  payload.dig(:payload, :model_properties, :id),
	  Thread.current[:message_uuid],
	  partition(res),
	  offset(res)
	]
	log_args << options.slice(:payload_version) if options[:payload_version].present?
	log(*log_args)
	end

	# @public API, used to make requests from outside the class - custom central push usecases.
	def make_request
		service_handler = get_service_handler(payload_type, jsonified_payload)
		# payload_type is added to suffix in the uuid of central payload, hence we are removing it from x-request-id.
		service_handler.headers['x-request-id'] = "#{payload.dig(:payload, :uuid)}"
		service_handler.make_request
	rescue Circuitbox::OpenCircuitError, Circuitbox::ServiceFailureError => e
		$central_sqs.send_message(message_body: {
			payload_type: payload_type,
			actual_payload: payload
		})
		Rails.logger.info "make_request :: exception :: #{e.inspect}"
		NewRelic::Agent.notice_error(e)
		nil
	end

	# @public API, used for specs
	def build_payload(options)
		klass = ActiveRecord::Base.const_get(options[:class_name])
    if klass.respond_to? :find_by
      id_key = options.dig(:central_properties, :id_key) || :id
      obj = klass.find_by("#{id_key}": options[:central_properties][:id])
      obj = klass.new.fetch_deleted_object(options) if obj.nil? && MODULE_CLASS_NAMES.include?(options[:class_name])

      # If object id deleted from DB and operation is other than `destroy` then suppress that event.
			if obj.nil? && options[:central_operation] != 'destroy'
				FsLogger.central("Build payload failed as object is null, account_id:#{Account.current.id}, id:#{options[:central_properties][:id]}, class name: #{options[:class_name]}")
				return
			end

      # only for non-destroy cases
      # Callback is set in after_destroy for destroy events. So when we do bulk destroy operation, there is a possibility
      # of sidekiq processing the destroy event even before the object is deleted from database. In those race conditions
      # When we try to render associations & central_heavy_fields we may get exception if the association is nil.
      # So explicitly added `options[:central_operation] != 'destroy'` condition.
      if obj && ( (klass == Account) || options[:central_operation] != 'destroy' )
        options[:central_properties].merge!(klass.blueprint.render_as_hash(obj, view: :central_heavy_fields)) unless SKIP_HEAVY_FIELDS.include?(options[:payload_type])
        options[:associations] = klass.blueprint.render_as_hash(obj, view: :central_associations) unless SKIP_ASSOCIATIONS.include?(options[:payload_type])

        if options[:central_changes]
          model_changes = options[:central_changes][:model_changes]
          options[:central_changes][:model_changes] = model_changes.present? ? obj.parse_model_changes(model_changes) : {}
        end
      end
    end

    options[:central_properties][:id] = options[:central_properties].delete(:duplicate_id) if options.dig(:central_properties, :duplicate_id).present?

		options[:view] = :v2
        options[:payload_version] = klass.payload_version unless options.key?(:payload_version)
		options[:class_name] = obj.class_name_for_central if obj && obj.respond_to?(:class_name_for_central)
		options[:class_name] = options.delete(:parent_class_name) if options.delete(:archived) && Account.current.ticket_archival?
		@payload = CentralBlueprint.render_as_hash(obj, options)
	end

	# @public API, used for specs
	# accessing internal blueprinter API - to consistently use YAJL for JSON serialisation.
	def jsonified_payload
		@jsonified_payload ||= Blueprinter.configuration.jsonify(payload)
	end

	# @public API, used for logging job completion, even from outside - when polling
	def log(uuid, account_id, status, actual_payload_type, object_id, request_uuid, partition = nil, offset = nil, options = nil)
		FsLogger.central("cuid:#{uuid},ruid:#{request_uuid},a:#{account_id},id:#{object_id}"\
			",pl:#{actual_payload_type},r:#{status},pt:#{partition},of:#{offset},"\
			"op:#{options.inspect}")
	end

	def partition(res)
		parsed_res_body(res.body)['partition']
	end

	def offset(res)
		parsed_res_body(res.body)['offset']
	end

	def parsed_res_body(body)
		@parsed_body ||= (JSON.parse(body) rescue {})
	end

	# @public API, used for polling SQS for pushing payloads to central - retry mechanism
	def self.poll_sqs
		# if the circuit resets before executing this method via kairos
		# but central is still down, we need to stop polling
		$central_sqs.before_poll do |_stats|
			throw :stop_polling if FreshpipeServices::ServiceHandler.open?(:central_service)
		end

		$central_sqs.bulk_poll do |message|
			message.deep_symbolize_keys!
			obj = FreshpipeServices::PushToCentral.new(message[:payload_type].to_sym)
			obj.payload = message[:actual_payload]
			res = obj.make_request

			obj.log(
				obj.payload.dig(:payload, :uuid),
				obj.payload[:account_id],
				res.code,
				obj.payload[:payload_type],
				obj.payload.dig(:payload, :model_properties, :id),
				obj.payload.dig(:payload, :event_info, :message_uuid),
				obj.partition(res),
				obj.offset(res)
			) if res
		end
	end
end
