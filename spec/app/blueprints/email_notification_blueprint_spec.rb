# frozen_string_literal: true

require 'rails_helper'
require 'spec_helper'

RSpec.describe EmailNotificationBlueprint, type: :blueprint do
  describe 'oncall email notification template' do
    describe 'ocs_template_export view' do
      let(:workspace) { @account.workspaces.primary_workspace }
      let(:email_template) { workspace.email_notifications.find_by(notification_type: template_type) }
      let(:blueprint) { EmailNotificationBlueprint.render_as_hash(email_template, view: :ocs_template_export) }

      context 'when notification type is OCS_EP_NOTIFICATION' do
        let(:template_type) { Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION }

        it 'appends the static footer to the email body' do
          expect(blueprint[:email_body]).to include(Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION_BODY_STATIC_FOOTER)
        end

        it 'renders the correct fields' do
          expect(blueprint.keys).to include(:email_body, :email_subject)
        end
      end

      context 'when notification type is not OCS_EP_NOTIFICATION' do
        let(:template_type) { Itil::EmailNotificationConstants::OCS_ESCALATION_NOTIFICATION }

        it 'returns the agent template as it is' do
          expect(blueprint[:email_body]).to eq(email_template.agent_template)
          expect(blueprint[:email_body]).not_to include(Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION_BODY_STATIC_FOOTER)
        end
      end
    end
  end

  context '# config_dependencies' do
    it 'should verify agents' do
      email_notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
      allow(email_notification).to receive(:agents).and_return([@agent])
      json = EmailNotificationBlueprint.render_as_json(email_notification, view: :config_dependencies)
      expect(json['dependencies'][0]['api_name']).to be_eql(@agent.api_name)
    end

    it 'should verify agents - nil scenario' do
      email_notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
      allow(email_notification).to receive(:agents).and_return([nil])
      EmailNotificationBlueprint.render_as_json(email_notification, view: :config_dependencies)
    rescue => e
      expect(e.class).to be_eql(NoMethodError)
    end
  end
end
