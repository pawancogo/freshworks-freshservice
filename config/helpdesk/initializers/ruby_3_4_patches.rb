# frozen_string_literal: true

# This is a workaround for Ruby 3.0+ where File.exists? is deprecated (https://bugs.ruby-lang.org/issues/17391)
# The only place where this patch is required is compass-1.0.3 gem. This patch can be removed once compass gem is deprecated
# in favour of a maintained alternative.
module FilePatch
  def self.included(base)
    base.singleton_class.class_eval do
      def exists?(...)
        exist?(...)
      end
    end
  end
end

File.include(FilePatch)

# This patch overrides the dynamic_form patch https://github.com/joelmoss/dynamic_form/blob/master/lib/active_model/dynamic_errors.rb#L24
# This patch is required as since ruby 3 =~ method is not available on Proc type
# This patch only reorders the flow of the if conditional to first handle proc and then for other types which
# requires =~. This patch can be cleaned up once dynamic_form gem is cleaned up
module ActiveModel
  class Errors
    # Redefine the ActiveModel::Errors::full_messages method:
    #  Returns all the full error messages in an array. 'Base' messages are handled as usual.
    #  Non-base messages are prefixed with the attribute name as usual UNLESS
    # (1) they begin with '^' in which case the attribute name is omitted.
    #     E.g. validates_acceptance_of :accepted_terms, :message => '^Please accept the terms of service'
    # (2) the message is a proc, in which case the proc is invoked on the model object.
    #     E.g. validates_presence_of :assessment_answer_option_id,
    #     :message => Proc.new { |aa| "#{aa.label} (#{aa.group_label}) is required" }
    #     which gives an error message like:
    #     Rate (Accuracy) is required
    def full_messages
      full_messages = []

      each do |error|
        if error.attribute == :base
          full_messages << error.message
        else
          attr_name = error.attribute.to_s.gsub('.', '_').humanize
          attr_name = @base.class.human_attribute_name(error.attribute, :default => attr_name)
          options = { :default => "%{attribute} %{message}", :attribute => attr_name }

          if error.message.is_a? Proc
            options[:default] = "%{message}"
            full_messages << I18n.t(:"errors.dynamic_format", **options.merge(:message => error.message.call(@base)))
          elsif error.message.is_a?(String) && error.message =~ /^\^/
            options[:default] = "%{message}"
            full_messages << I18n.t(:"errors.dynamic_format", **options.merge(:message => error.message[1..-1]))
          else
            full_messages << I18n.t(:"errors.format", **options.merge(:message => error.message))
          end
        end
      end

      full_messages
    end
  end
end
