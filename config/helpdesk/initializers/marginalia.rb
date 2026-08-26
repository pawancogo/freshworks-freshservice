Marginalia::Comment.components = [:request_id, :jid, :sid]

module Marginalia
  module Comment
    def self.jid
      if marginalia_job.present?
        marginalia_job["jid"]
      end
    end

    # Front request_id or parent job_id which generated the job.
    def self.sid
      if marginalia_job.present?
        value = marginalia_job[:message_uuid]
        value.inspect
      end
    end
  end
end

Marginalia::SidekiqInstrumentation.enable!