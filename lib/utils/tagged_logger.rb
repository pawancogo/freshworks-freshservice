# frozen_string_literal: true
# rubocop:disable all
module Utils
  module TaggedLogger
    # option :sdt = skip default tags
    # option :nrel = log in NewRelic
    # option :sout = log in stdout

    # NOTE: THIS FUNCTION MUST ALWAYS RETURN A TRUTHY VALUE, MAKING THE RETURN VALUE NON TRUTHY IS A BREAKING CHANGE

    def self.info(message, *tags, **options)
      if !options[:sdt]
        tags.push("a=#{Account.current.try(:id).inspect}")
        tags.push("ws=#{Workspace.current.try(:display_id).inspect}")
      end
      tags.map! { |t| t.inspect.prepend('[').concat(']') }
      tagged_message = "#{tags.join(' ')} #{message}"

      Rails.logger.info(tagged_message)
      puts(tagged_message) if options[:sout]
      if options[:nrel]
        e = StandardError.new(tagged_message)
        e.set_backtrace(caller)
        NewRelic::Agent.notice_error(e)
      end

      true
    rescue => e
      Rails.logger.info("Utils::TaggedLogger#info exception | message = #{e.message}")
      Rails.logger.info("#{message} #{tags}")
      true
    end
  end
end
# rubocop:enable all
