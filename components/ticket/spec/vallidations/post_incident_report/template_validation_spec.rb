# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe PostIncidentReport::TemplateValidation do
  include WorkspaceHelper

  before do
    Helpdesk::PostIncidentReportTemplate.where(account_id: @account.id).delete_all
  end

  let(:params) { { workspace_id: Workspace.primary_workspace_display_id, template_id: template.id} }
  let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }

  describe '#call' do
    let(:params) { { action: 'create' } }

    it 'instantiates the corresponding validation class' do
      expect(described_class::Create).to receive(:new).with(params, nil, params[:action])
      described_class.call(params, nil, params[:action])
    end
  end

  describe PostIncidentReport::TemplateValidation::Create, type: :model do
    let(:attachment) { Account.current.attachments.create(description: Faker::Lorem.characters(number: 10), account_id: Account.current.id) }
    let(:valid_params) do
      {
        name: Faker::Name.name,
        template_data: Ticket::PostIncidentReport::Constants.default_template,
        attachment: { id: attachment.id, channel_name: Faker::Lorem.word, ti: SecureRandom.uuid }
      }
    end

    describe 'Validations' do
      context 'with valid params' do
        it 'is valid with all required fields' do
          validation = described_class.new(valid_params, 'create')
          expect(validation.valid?).to eq(true)
        end
      end

      context 'when name is missing' do
        it 'is invalid' do
          params = valid_params.except(:name)
          validation = described_class.new(params, 'create')
          expect(validation.valid?).to eq(false)
          expect(validation.errors).to be_of_kind(:name, :missing_field)
        end
      end

      context 'when both template_data and attachment are missing' do
        it 'is invalid' do
          params = valid_params.except(:template_data, :attachment)
          validation = described_class.new(params, 'create')
          expect(validation.valid?).to eq(false)
          expect(validation.errors[:base]).to include('Either content_html or attachment must be present')
        end
      end

      context 'with is_related_incident_enabled key in params' do
        let(:valid_params) { { name: Faker::Name.name, template_data: Faker::Lorem.name, is_related_incident_enabled: true } }

        it 'passes validator' do
          validation = described_class.new(valid_params, 'create')
          expect(validation.valid?).to eq(true)
        end
      end

      context 'when attachment is incomplete due to missing keys' do
        it 'is invalid when both channel_name and ti are missing' do
          params = valid_params.merge(attachment: { id: attachment.id })
          validation = described_class.new(params, 'create')
          expect(validation.valid?).to eq(false)
        end

        it 'is invalid when ti is missing' do
          params = valid_params.merge(attachment: { id: attachment.id, channel_name: Faker::Lorem.word })
          validation = described_class.new(params, 'create')
          expect(validation.valid?).to eq(false)
          expect(validation.errors.details[:attachment].first).to eq({error: :datatype_mismatch, expected_data_type: String, code: :missing_field, nested_field: :ti})
        end
      end

      context 'with invalid data types' do
        it 'is invalid if name is not a string' do
          params = valid_params.merge(name: 1)
          validation = described_class.new(params, 'create')
          expect(validation.valid?).to eq(false)
          expect(validation.errors).to be_of_kind(:name, :datatype_mismatch)
        end

        it 'is invalid if template_data is empty' do
          params = valid_params.merge(template_data: '')
          validation = described_class.new(params, 'create')
          expect(validation.valid?).to eq(false)
          expect(validation.errors).to be_of_kind(:template_data, :too_long_too_short)
        end

        it 'is invalid if ti is not a string' do
          params = valid_params.merge(attachment: { id: attachment.id, ti: 1, channel_name: Faker::Lorem.word })
          validation = described_class.new(params, 'create')
          expect(validation.valid?).to eq(false)
          expect(validation.errors).to be_of_kind(:attachment, :datatype_mismatch)
        end
      end

      context 'when the template limit is reached' do
        it 'is invalid' do
          allow(Workspace.current.post_incident_report_templates).to receive(:where).and_return(double(count: 26))
          validation = described_class.new(valid_params, 'create')
          expect(validation.valid?).to eq(false)
          expect(validation.errors.details[:base].first).to eq({error: :invalid, count: 25})
        end
      end
    end
  end

  describe PostIncidentReport::TemplateValidation::Update, type: :model do
    subject { described_class.new(params, template, 'update') }

    context 'with valid params for state' do
      let(:params) { super().merge(state: 1) }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'with valid params for is_related_incident_enabled' do
      let(:params) { super().merge(is_related_incident_enabled: true) }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'with valid params for name' do
      let(:params) { super().merge(name: Faker::Lorem.name) }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'with valid params for template_data' do
      let(:params) { super().merge(template_data: Faker::Lorem.name) }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'with invalid state value' do
      let(:params) { super().merge(state: 'invalid') }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
        expect(validator.errors).to be_of_kind(:state, :not_included)
      end
    end

    context 'when state is not provided in params' do
      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when is_related_incident_enabled is not provided in params' do
      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when template is default while updating the state' do
      let(:default_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 0, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME) }
      let(:params) { super().merge(state: 1) }

      it 'passes validator' do
        validator = described_class.new(params, default_template, 'update')
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when template is marked as primary while updating the name' do
      let(:primary_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 1, primary: 1) }
      let(:params) { super().merge(name: Faker::Lorem.name) }

      it 'passes validator' do
        validator = described_class.new(params, primary_template, 'update')
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when template is marked as primary while updating the template_data' do
      let(:primary_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 1, primary: 1) }
      let(:params) { super().merge(template_data: Faker::Lorem.name) }

      it 'passes validator' do
        validator = described_class.new(params, primary_template, 'update')
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when template is marked as primary it should throws an error while updating the state' do
      let(:primary_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 1, primary: 1) }
      let(:params) { super().merge(state: 0) }

      it 'fails validator' do
        validator = described_class.new(params, primary_template, 'update')
        expect(validator.valid?).to be_falsey
        expect(validator.errors.details[:state].first).to eq({error: :cannot_perform_this_action_template, type: 'primary'})
      end
    end

    context 'when template is default it should throws an error while updating the name' do
      let(:default_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 1, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME) }
      let(:params) { super().merge(name: Faker::Lorem.name) }

      it 'fails validator' do
        validator = described_class.new(params, default_template, 'update')
        expect(validator.valid?).to be_falsey
        expect(validator.errors.details[:default].first).to eq({error: :cannot_perform_this_action_template, type: 'default'})
      end
    end

    context 'when template is default it should throws an error while updating the template_data' do
      let(:default_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 1, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME) }
      let(:params) { super().merge(template_data: Faker::Lorem.name) }

      it 'fails validator' do
        validator = described_class.new(params, default_template, 'update')
        expect(validator.valid?).to be_falsey
        expect(validator.errors.details[:default].first).to eq({error: :cannot_perform_this_action_template, type: 'default'})
      end
    end
  end

  describe PostIncidentReport::TemplateValidation::MarkAsPrimary, type: :model do
    subject { described_class.new(params, template, 'mark-as-primary') }

    context 'with valid params' do
      let(:active_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 1, primary: 0) }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end

      it 'passes validator' do
        validator = described_class.new(params, active_template, 'mark-as-primary')
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when template is inactive it should throws an error while updating' do
      let(:inactive_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 0, primary: 0) }

      it 'fails validator' do
        validator = described_class.new(params, inactive_template, 'mark-as-primary')
        expect(validator.valid?).to be_falsey
        expect(validator.errors.details[:state].first).to eq({error: :cannot_perform_this_action_template, type: 'inactive'})
      end
    end

    context 'with invalid primary value' do
      let(:params) { super().merge(primary: 'invalid') }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end
  end

  describe PostIncidentReport::TemplateValidation::Export, type: :model do
    subject { described_class.new(params, template, 'export') }

    context 'with valid params' do
      let(:params) { super().tap { |hsh| hsh[:type] = 'docx' } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when type is not provided in params' do
      it 'passes validator' do
        expect(subject.valid?).to be_truthy
      end
    end

    context 'when type has invalid value' do
      let(:params) { super().tap { |hsh| hsh[:type] = 'invalid' } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
        expect(validator.errors).to be_of_kind(:type, :not_included)
      end
    end
  end

  describe PostIncidentReport::TemplateValidation::Destroy, type: :model do
    subject { described_class.new(params, template, 'destroy') }

    context 'with valid params' do
      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when template is marked as primary it should throws an error while deleting' do
      let(:primary_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 1, primary: 1) }

      it 'fails validator' do
        validator = described_class.new(params, primary_template, 'destroy')
        expect(validator.valid?).to be_falsey
        expect(validator.errors.details[:primary].first).to eq({error: :cannot_perform_this_action_template, type: 'primary'})
      end
    end

    context 'when template is default it should throws an error while deleting' do
      let(:default_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: 1, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME) }

      it 'fails validator' do
        validator = described_class.new(params, default_template, 'destroy')
        expect(validator.valid?).to be_falsey
        expect(validator.errors.details[:default].first).to eq({error: :cannot_perform_this_action_template, type: 'default'})
      end
    end
  end

  describe PostIncidentReport::TemplateValidation::FetchTransformedContent, type: :model do
    subject { described_class.new(params, nil, 'fetch_transformed_content') }

    context 'with valid params' do
      let(:params) { { token: 'output_file.html' } }
      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when token is not provided in params' do
      let(:params) { { } }
      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
        expect(validator.errors).to be_of_kind(:token, :missing_field)
      end
    end

    context 'when type is nil/blank' do
      let(:params) { { token: nil } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
        expect(validator.errors).to be_of_kind(:token, :blank)
      end
    end
  end
end
