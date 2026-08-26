# frozen_string_literal: true
class FsLogger
	class << self
		[:big_brother, :application, :sidekiq_bb, :central, :discovery, :virtual_agent, :workflow, :probe_scan, :sidekiq_nq, :karafka, :supervisor, :workflow_exec, :sql_query, :journey_service_requests, :consumed_events, :copilot].each do |logger|
			define_method logger do |msg, level = :info|
				newrelic_begin_rescue { instance(logger).public_send(level, msg) }
			end
		end

		def set_job_id(job_id)
			RequestStore.write(:jid, job_id)
		end

		def import(message, level = :info)
			ImportLogsHelper.central_push(message[0...message.index(",/")])
			newrelic_begin_rescue { instance(:import_error, ImportLogger).public_send(level, message) }
		end

		def instance(logger, logger_klass = CustomLogger)
			return class_variable_get(:"@@#{logger}") if class_variable_defined?(:"@@#{logger}")
			class_variable_set :"@@#{logger}", logger_klass.new("#{Rails.root}/log/#{logger}.log")
		end
	end
end
