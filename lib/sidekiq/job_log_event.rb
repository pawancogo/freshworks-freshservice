# frozen_string_literal: true
module Sidekiq
  class JobLogEvent
    attr_reader :msg, :params, :options

    def initialize(msg: , params: , options: {})
      @msg = msg
      @params = params
      @options = options
     end

    def to_log_line
      [
        "wkr=#{worker_class}",
        "q=#{queue}",
        "sq=#{server_queue}",
        "a=#{account_id}",
        "r=#{response_time}",
        "j=#{job_id}",
        "uid=#{uuid}",
        "et=#{enqueued_at}",
        "pt=#{start_time}",
        "st=#{status}",
        "sz=#{payload_size}",
        "wt=#{rounded(queue_wait_time)}",
        "drn=#{rounded(total_service_time)}",
        ("jt=#{options[:job_tag]}" if options[:job_tag])
      ].compact.join(',')

     end

    private

    def worker_class
      (msg['args'] && msg['args'].first && msg['args'].first[:klass]) ? msg['args'].first[:klass] : msg['class']
     end

    def queue
      msg['ori_que'] || msg['queue']
    end

    def server_queue
      msg['queue']
    end

    def account_id
      msg['account_id'] || params[:account_id]
     end

    def response_time
      msg['response_time']
     end

    def job_id
      msg['jid']
     end

    def uuid
      msg['uuid']
     end

    # rubocop:disable Cop/CopDisableFinder, Rails/TimeZone
    def enqueued_at
      Time.at(msg['created_at'] || Time.now)
    end
    # rubocop:enable Cop/CopDisableFinder, Rails/TimeZone

    def start_time
      msg['start_time']
     end

    def status
      options[:status]
     end

    def payload_size
      msg['sz'] ? msg['sz'] : params.to_s.bytesize
     end

    def queue_wait_time
      (msg['start_time'].nil? or msg['created_at'].nil?) ? 0 : (msg['start_time'] - msg['created_at']).to_f
     end

    def total_service_time
      msg['response_time'] + queue_wait_time
     end

    def rounded(val)
      val.round(2)
     end
  end
end
