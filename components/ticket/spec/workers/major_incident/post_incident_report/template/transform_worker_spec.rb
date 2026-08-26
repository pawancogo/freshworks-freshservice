# frozen_string_literal: true

require_relative '../../../../spec_helper'

module MajorIncident
  module PostIncidentReport
    module Template
      RSpec.describe TransformWorker, type: :worker do
        let(:attachment) { Account.current.attachments.create(description: Faker::Lorem.characters(number: 10), account_id: Account.current.id) }
        let(:args) { { attachment: { channel_name: Faker::Lorem.word, ti: SecureRandom.uuid, id: attachment.id }, current_user_id: User.first.id, context_type: 'transform_pir_template' } }

        it { is_expected.to be_processed_in :pir_custom_template }

        describe '#perform' do
          it 'should receive call if feature and flag enabled' do
            allow_any_instance_of(Account).to receive(:major_incident?).and_return(true)
            expect_any_instance_of(MajorIncident::PostIncidentReport::Template::TransformService).to receive(:call)
            described_class.new.perform(args)
          end
        end
      end
    end
  end
end
