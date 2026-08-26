# frozen_string_literal: true

# Captures Mail::Message instances via Mail::Message#delivery_method (same pattern as
# spec/mailers/email_config_notifier_spec.rb + MockSMTP). Test env sets
# ActionMailer::Base.perform_deliveries = false globally, so we must enable it while
# capturing; mailer specs get this from ActionMailer::TestCase::Behavior (type: :mailer).
module CustomMailboxProcessorMailHelper
  attr_reader :mail_delivery_collector

  def attach_mail_delivery_collector
    @original_perform_deliveries = ActionMailer::Base.perform_deliveries
    ActionMailer::Base.perform_deliveries = true
    @mail_delivery_collector = build_mail_delivery_collector
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mail_delivery_collector)
    @mail_delivery_collector
  end

  def detach_mail_delivery_collector
    @mail_delivery_collector&.clear!
    @mail_delivery_collector = nil
    return unless instance_variable_defined?(:@original_perform_deliveries)

    ActionMailer::Base.perform_deliveries = @original_perform_deliveries
    remove_instance_variable(:@original_perform_deliveries)
  end

  private

  # Anonymous collector (no nested constant) so Zeitwerk/Naming does not apply.
  def build_mail_delivery_collector
    mails = []
    Object.new.tap do |collector|
      collector.define_singleton_method(:mails) { mails }
      collector.define_singleton_method(:deliver!) { |mail| mails << mail }
      collector.define_singleton_method(:clear!) { mails.clear }
    end
  end
end
